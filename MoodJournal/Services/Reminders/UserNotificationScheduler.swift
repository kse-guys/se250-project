import Foundation
import UserNotifications

struct UserNotificationScheduler: NotificationScheduler {
    nonisolated static let identifier = "daily-mood-reminder"
    private let center = UNUserNotificationCenter.current()

    func authorizationStatus() async -> ReminderAuthorization {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: .allowed
        case .notDetermined: .notDetermined
        case .denied: .denied
        @unknown default: .denied
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound])
    }

    func currentReminder() async -> DateComponents? {
        let requests = await center.pendingNotificationRequests()
        let trigger = requests.first { $0.identifier == Self.identifier }?.trigger as? UNCalendarNotificationTrigger
        return trigger?.dateComponents
    }

    func scheduleDailyReminder(at time: DateComponents) async throws {
        try await center.add(Self.makeRequest(at: time))
    }

    func cancelDailyReminder() {
        center.removePendingNotificationRequests(withIdentifiers: [Self.identifier])
    }

    static func makeRequest(at time: DateComponents) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "How are you feeling?"
        content.body = "Take a moment to log today's mood."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(
            dateMatching: DateComponents(hour: time.hour, minute: time.minute), repeats: true
        )
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }
}

#if DEBUG
final class StubNotificationScheduler: NotificationScheduler {
    let granted: Bool
    private var authorization: ReminderAuthorization = .notDetermined
    private var time: DateComponents?

    init(granted: Bool) {
        self.granted = granted
    }

    func authorizationStatus() async -> ReminderAuthorization { authorization }

    func requestAuthorization() async throws -> Bool {
        authorization = granted ? .allowed : .denied
        return granted
    }

    func currentReminder() async -> DateComponents? { time }
    func scheduleDailyReminder(at time: DateComponents) async throws { self.time = time }
    func cancelDailyReminder() { time = nil }
}
#endif
