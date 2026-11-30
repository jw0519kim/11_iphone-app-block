import Foundation
import UserNotifications

/// When the chosen open time runs out while the user is still inside YouTube/Instagram/the game,
/// iOS gives no way for MindGate to bring itself to the front on its own (only Screen Time's
/// FamilyControls can, which needs Apple approval + a paid account).
/// So at expiry MindGate posts a notification; tapping it opens the journal (1 min / 50 chars again).
/// Leaving the app and opening it again also goes through the gate, since the pass has expired.
enum PassExpiryNotifier {
    static let appKey = "mindgate.app"

    private static func id(_ app: TargetApp) -> String { "pass-expiry.\(app.rawValue)" }

    static func requestAuthorization() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func schedule(_ app: TargetApp, at expiry: Date, minutes: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Time's up for \(app.displayName)"
        content.body = "Your \(formatMinutes(minutes)) are over. Tap to write in MindGate before you continue."
        content.sound = .default
        content.userInfo = [appKey: app.rawValue]

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(1, expiry.timeIntervalSinceNow), repeats: false)
        // Same identifier per app → a new pass replaces the old reminder
        let request = UNNotificationRequest(identifier: id(app), content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancel(_ app: TargetApp) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id(app)])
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
