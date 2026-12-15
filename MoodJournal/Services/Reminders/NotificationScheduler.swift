import Foundation

enum ReminderAuthorization: Equatable {
    case notDetermined
    case allowed
    case denied
}

@MainActor
protocol NotificationScheduler {
    func authorizationStatus() async -> ReminderAuthorization
    func requestAuthorization() async throws -> Bool
    func currentReminder() async -> DateComponents?
    func scheduleDailyReminder(at time: DateComponents) async throws
    func cancelDailyReminder()
}
