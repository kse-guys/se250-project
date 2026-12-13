import Combine
import XCTest
@testable import MoodJournal

/// Answers every request from `handler` instead of the network.
final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    nonisolated(unsafe) static var lastRequest: URLRequest?

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lastRequest = request
        do {
            guard let handler = Self.handler else { throw URLError(.unknown) }
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class OpenMeteoWeatherServiceTests: XCTestCase {
    private let kyiv = Coordinate(latitude: 50.4501234, longitude: 30.5234567)
    private var service: OpenMeteoWeatherService!

    override func setUp() {
        super.setUp()
        service = OpenMeteoWeatherService(session: StubURLProtocol.makeSession())
    }

    override func tearDown() {
        StubURLProtocol.handler = nil
        StubURLProtocol.lastRequest = nil
        super.tearDown()
    }

    private func respond(status: Int, body: String) {
        StubURLProtocol.handler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }
    }

    private func failure(of result: Result<WeatherSnapshot, WeatherError>?) -> WeatherError? {
        guard case .failure(let error) = result else { return nil }
        return error
    }

    /// Shape copied from a real Open-Meteo response (2026-12-12).
    private let realResponse = """
    {"latitude":50.423317,"longitude":30.491209,"generationtime_ms":0.04,"utc_offset_seconds":0,
     "timezone":"GMT","timezone_abbreviation":"GMT","elevation":169.0,
     "current_units":{"time":"iso8601","interval":"seconds","temperature_2m":"°C","weather_code":"wmo code"},
     "current":{"time":"2026-12-12T18:15","interval":900,"temperature_2m":-1.9,"weather_code":71}}
    """

    func testRequestUsesRoundedCoordinatesAndAsksForCurrentWeather() throws {
        let url = OpenMeteoWeatherService.requestURL(for: kyiv)
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)

        XCTAssertEqual(url.host, "api.open-meteo.com")
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(items.first { $0.name == "latitude" }?.value, "50.45")
        XCTAssertEqual(items.first { $0.name == "longitude" }?.value, "30.52")
        XCTAssertEqual(items.first { $0.name == "current" }?.value, "temperature_2m,weather_code")
    }

    func testDecodesARealResponse() {
        respond(status: 200, body: realResponse)

        let result = awaitResult(service.currentWeather(at: kyiv))

        XCTAssertEqual(try? result?.get(), WeatherSnapshot(condition: .snow, temperatureC: -1.9))
        XCTAssertEqual(StubURLProtocol.lastRequest?.url, OpenMeteoWeatherService.requestURL(for: kyiv))
    }

    func testHTTPErrorBecomesBadStatus() {
        respond(status: 400, body: #"{"error":true,"reason":"Latitude must be in range of -90 to 90°."}"#)

        let result = awaitResult(service.currentWeather(at: kyiv))

        XCTAssertEqual(failure(of: result), .badStatus(400))
    }

    func testUnexpectedJSONBecomesDecodingError() {
        respond(status: 200, body: #"{"current":{"temperature":"warm"}}"#)

        let result = awaitResult(service.currentWeather(at: kyiv))

        XCTAssertEqual(failure(of: result), .decoding)
    }

    func testNetworkFailureBecomesNetworkError() {
        StubURLProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }

        let result = awaitResult(service.currentWeather(at: kyiv))

        guard case .failure(.network) = result else { return XCTFail("Expected .network, got \(String(describing: result))") }
    }

    func testWMOCodesMapToConditions() {
        let expected: [Int: WeatherSnapshot.Condition] = [
            0: .clear, 1: .clear, 2: .cloudy, 3: .cloudy, 45: .fog, 48: .fog,
            51: .rain, 61: .rain, 67: .rain, 80: .rain, 82: .rain,
            71: .snow, 77: .snow, 85: .snow, 86: .snow,
            95: .storm, 99: .storm, 123: .cloudy
        ]
        for (code, condition) in expected {
            XCTAssertEqual(OpenMeteoWeatherService.condition(forWMOCode: code), condition, "WMO \(code)")
        }
    }

    func testCoordinateRoundingForPrivacy() {
        XCTAssertEqual(Coordinate(latitude: 50.4561, longitude: -0.1249).roundedForPrivacy,
                       Coordinate(latitude: 50.46, longitude: -0.12))
    }
}
