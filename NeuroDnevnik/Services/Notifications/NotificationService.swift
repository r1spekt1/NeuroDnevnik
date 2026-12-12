import Foundation
import UserNotifications

/// Local notifications: duration follow-up (4 h after an entry) and the 08:00 therapy reminder.
enum NotificationService {
    static func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// „Kad je bol prestala?“ 4 hours after saving an attack without a duration.
    static func scheduleDurationFollowUp(attackID: UUID, after seconds: TimeInterval = 4 * 3600) async {
        guard await requestAuthorization() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Neuro Dnevnik"
        content.body = "Kad je bol prestala? Dodaj trajanje napada."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: "duration-\(attackID)", content: content, trigger: trigger))
    }

    static func cancelDurationFollowUp(attackID: UUID) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["duration-\(attackID)"])
    }

    /// Daily reminder for the prophylaxis.
    static func scheduleTherapyReminder(name: String, hour: Int, minute: Int) async {
        guard await requestAuthorization() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Terapija"
        content.body = "Vrijeme je za \(name)."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute), repeats: true)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: "therapy", content: content, trigger: trigger))
    }

    static func cancelTherapyReminder() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["therapy"])
    }
}
