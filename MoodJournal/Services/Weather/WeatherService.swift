import Combine
import Foundation

nonisolated enum WeatherError: Error, Equatable, Sendable {
    case location(LocationError)
    case network(String)
    case badStatus(Int)
    case decoding
    case timedOut
}

/// Fetches the current weather for a coordinate (ADR 007).
nonisolated protocol WeatherService: Sendable {
    /// Values may arrive on any queue; `CurrentWeatherProvider` moves them to main.
    func currentWeather(at coordinate: Coordinate) -> AnyPublisher<WeatherSnapshot, WeatherError>
}

/// Open-Meteo's free forecast API: no key, HTTPS, JSON.
/// Example: `/v1/forecast?latitude=50.45&longitude=30.52&current=temperature_2m,weather_code`
/// returns `{"current": {"temperature_2m": -1.9, "weather_code": 1, ...}, ...}`.
nonisolated final class OpenMeteoWeatherService: WeatherService {
    static let baseURL = URL(string: "https://api.open-meteo.com/v1/forecast")!

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    deinit { Lifecycle.logDeinit(self) }

    func currentWeather(at coordinate: Coordinate) -> AnyPublisher<WeatherSnapshot, WeatherError> {
        session.dataTaskPublisher(for: Self.requestURL(for: coordinate))
            .mapError { WeatherError.network($0.localizedDescription) }
            .tryMap { try Self.snapshot(from: $0.data, response: $0.response) }
            .mapError { $0 as? WeatherError ?? .decoding }
            .eraseToAnyPublisher()
    }

    /// The request URL. Coordinates are rounded to about 1 km first (privacy).
    static func requestURL(for coordinate: Coordinate) -> URL {
        let rounded = coordinate.roundedForPrivacy
        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", rounded.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", rounded.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code")
        ]
        return components.url!
    }

    static func snapshot(from data: Data, response: URLResponse) throws -> WeatherSnapshot {
        guard let http = response as? HTTPURLResponse else { throw WeatherError.badStatus(-1) }
        guard (200..<300).contains(http.statusCode) else { throw WeatherError.badStatus(http.statusCode) }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data) else {
            throw WeatherError.decoding
        }
        return WeatherSnapshot(condition: condition(forWMOCode: decoded.current.weatherCode),
                               temperatureC: decoded.current.temperature)
    }

    /// Maps a WMO weather interpretation code to our six conditions.
    static func condition(forWMOCode code: Int) -> WeatherSnapshot.Condition {
        switch code {
        case 0, 1: .clear
        case 2, 3: .cloudy
        case 45, 48: .fog
        case 51...67, 80...82: .rain
        case 71...77, 85, 86: .snow
        case 95...99: .storm
        default: .cloudy
        }
    }

    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature: Double
            let weatherCode: Int

            enum CodingKeys: String, CodingKey {
                case temperature = "temperature_2m"
                case weatherCode = "weather_code"
            }
        }

        let current: Current
    }
}
