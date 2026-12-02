import Foundation
import UserNotifications

/// When the chosen open time runs out while the user is still inside YouTube/Instagram/the game,
/// iOS gives no way for MindGate to bring itself to the front on its own (only Screen Time's
/// FamilyControls can, which needs Apple approval + a paid account).
/// So at the exact expiry time MindGate posts a notification, then repeats it every minute until the
/// user goes back through the journal (1 min / 50 chars again); tapping it opens the journal.
/// Leaving the app and opening it again is blocked right away, since the pass has expired.
enum PassExpiryNotifier {
    static let appKey = "mindgate.app"

    /// Reminders after the first one (one per minute). iOS allows 64 pending notifications in total.
    private static let followUps = 15

    private static func ids(_ app: TargetApp) -> [String] {
        (0...followUps).map { "pass-expiry.\(app.rawValue).\($0)" }
    }

    static func requestAuthorization() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func schedule(_ app: TargetApp, at expiry: Date, minutes: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Time's up for \(app.displayName)"
        content.body = "Your \(formatMinutes(minutes)) are over. \(app.displayName) is blocked again — tap to write in MindGate."
        content.sound = .default
        content.userInfo = [appKey: app.rawValue]

        cancel(app)   // a new pass replaces the old reminders
        let center = UNUserNotificationCenter.current()
        for (i, id) in ids(app).enumerated() {
            let fire = expiry.addingTimeInterval(TimeInterval(i * 60))
            let trigger = UNTimeIntervalNotificationTrigger(
                timeInterval: max(1, fire.timeIntervalSinceNow), repeats: false)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    static func cancel(_ app: TargetApp) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids(app))
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids(app))
    }
}

/// Routes a tapped "Time's up" notification to the journal screen.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let raw = response.notification.request.content.userInfo[PassExpiryNotifier.appKey] as? String,
           let app = TargetApp(rawValue: raw) {
            Task { @MainActor in
                if !PassStore.isValid(app) { GateStore.shared.begin(app) }
            }
        }
        completionHandler()
    }

    /// Show the banner even if MindGate itself happens to be in front
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
