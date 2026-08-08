import Foundation
import UserNotifications

/// One knock, only when it lands. Schedules a single local notification for a
/// letter's arrival — no badges, no streaks, nothing while it's in the air.
enum NotificationService {

    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        await MainActor.run { UserStore.shared.notificationsAllowed = granted }
        return granted
    }

    /// Schedule the arrival knock at the letter's due date.
    static func scheduleArrival(for letter: StoredLetter) {
        guard let due = letter.dueAt, due > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = "Pigeon"
        content.body = "\(letter.correspondentName)'s letter has landed"
        content.sound = .default
        content.userInfo = ["letterID": letter.id.uuidString]

        let interval = max(1, due.timeIntervalSinceNow)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: letter.id.uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancel(for letter: StoredLetter) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [letter.id.uuidString])
    }
}
