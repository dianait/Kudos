import Foundation
import UserNotifications

/// Opt-in local notification every Sunday evening inviting the user to
/// write down a kudo. Nothing leaves the device.
@MainActor
enum WeeklyReminder {
    nonisolated static let identifier = "weekly-kudos-reminder"
    /// Sunday (Gregorian weekday 1) at 19:00 local time.
    static let weekday = 1
    static let hour = 19
    /// Language and week's texts of the last reminder scheduled by this process.
    private static var lastScheduled: String?

    /// Asks for permission if needed and schedules the reminder.
    /// Returns false when notifications are not allowed.
    static func enable(repository: AccomplishmentRepositoryProtocol) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        await schedule(repository: repository)
        return true
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }

    /// Re-creates the request with the current language and the week's kudos.
    /// Notification content is fixed when scheduled, so the app calls this
    /// when it goes to the background; does nothing if permission was revoked meanwhile.
    static func refreshIfAuthorized(repository: AccomplishmentRepositoryProtocol) async {
        guard await authorizationStatus() == .authorized else { return }
        await schedule(repository: repository, skipIfUnchanged: true)
    }

    private static func composer() -> WeeklyReminderComposer {
        WeeklyReminderComposer(
            writer: OnDeviceReminderWriter(),
            fixed: ReminderContent(title: Copies.Reminder.title, body: Copies.Reminder.body)
        )
    }

    /// Reads the status off the main actor so only the (Sendable) enum crosses back.
    private nonisolated static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    private static func schedule(repository: AccomplishmentRepositoryProtocol, skipIfUnchanged: Bool = false) async {
        let items = (try? repository.fetchAllSortedByDateDescending()) ?? []
        let language = LocalizationManager.shared.currentLanguage
        // Leaving the app calls this every time: ask the model only when the inputs changed.
        let inputs = ([language] + WeeklyReminderComposer.weekTexts(items: items, now: .now)).joined(separator: "\n")
        if skipIfUnchanged, inputs == lastScheduled { return }
        lastScheduled = inputs
        let text = await composer().content(items: items, languageCode: language)
        let content = UNMutableNotificationContent()
        content.title = text.title
        content.body = text.body
        content.sound = .default
        content.categoryIdentifier = identifier

        var components = DateComponents()
        components.weekday = weekday
        components.hour = hour
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await UNUserNotificationCenter.current().add(request)
    }
}

/// Tapping the reminder opens the app on the editor, ready to type: the
/// notification already asked for a kudo. Set as the notification center's
/// delegate at launch, so taps that cold-launch the app are not missed.
@MainActor
@Observable
final class ReminderTapHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderTapHandler()

    /// Set by a tap on the reminder; the main screen opens the editor and
    /// clears it.
    var opensEditor = false

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.notification.request.content.categoryIdentifier == WeeklyReminder.identifier
        else { return }
        await MainActor.run { opensEditor = true }
    }
}
