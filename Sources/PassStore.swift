import Foundation

/// Grants a temporary pass to an app after the user taps "Yes" (duration chosen by the user).
/// While the pass is valid, "Check Pass" returns true, so the app opens directly — leave and
/// reopen it as often as you like. The moment it expires, the next open goes through MindGate.
/// There is no other grace period.
/// The Shortcuts automation runs every time YouTube opens, so without a pass we'd loop:
/// MindGate → YouTube → MindGate → ...
/// UserDefaults is thread-safe, so App Intents (background) can call this directly.
enum PassStore {
    private static func key(_ app: TargetApp) -> String { "pass.\(app.rawValue)" }

    private static let pendingAlarmKey = "alarm.pending"
    /// An alarm counts as "this pass just ran out" only this close to the expiry,
    /// so unrelated alarms (e.g. tomorrow's wake-up) don't open the journal.
    private static let alarmWindow: TimeInterval = 5 * 60
    private static let alarmEarlyTolerance: TimeInterval = 5

    /// The expiry is rounded up to a whole minute because Clock alarms have no seconds:
    /// the alarm must not go off while the pass is still valid.
    @discardableResult
    static func grant(_ app: TargetApp, minutes: Int) -> Date {
        let exact = Date().addingTimeInterval(TimeInterval(Rules.clampPass(minutes) * 60))
        let expiry = Date(timeIntervalSinceReferenceDate: (exact.timeIntervalSinceReferenceDate / 60).rounded(.up) * 60)
        UserDefaults.standard.set(expiry, forKey: key(app))
        UserDefaults.standard.set(expiry, forKey: pendingAlarmKey)
        return expiry
    }

    /// The time ("HH:mm") the Save Note shortcut should set an alarm for. Handed out once per pass;
    /// empty when there's nothing to set (e.g. the note was saved after "No").
    static func takePendingAlarmTime() -> String {
        defer { UserDefaults.standard.removeObject(forKey: pendingAlarmKey) }
        guard let d = UserDefaults.standard.object(forKey: pendingAlarmKey) as? Date, d > Date() else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }

    /// The app whose pass has just run out and hasn't been through the journal yet.
    static func justExpired() -> TargetApp? {
        let now = Date()
        return TargetApp.allCases
            .compactMap { app -> (TargetApp, Date)? in
                guard let d = UserDefaults.standard.object(forKey: key(app)) as? Date,
                      d <= now.addingTimeInterval(alarmEarlyTolerance),
                      now.timeIntervalSince(d) < alarmWindow else { return nil }
                return (app, d)
            }
            .max { $0.1 < $1.1 }?.0
    }

    static func isValid(_ app: TargetApp) -> Bool {
        guard let expiry = UserDefaults.standard.object(forKey: key(app)) as? Date else { return false }
        return expiry > Date()
    }

    static func expiry(_ app: TargetApp) -> Date? {
        guard let d = UserDefaults.standard.object(forKey: key(app)) as? Date, d > Date() else { return nil }
        return d
    }

    static func revoke(_ app: TargetApp) {
        UserDefaults.standard.removeObject(forKey: key(app))
    }
}
