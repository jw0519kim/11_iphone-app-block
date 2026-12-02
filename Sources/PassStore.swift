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

    @discardableResult
    static func grant(_ app: TargetApp, minutes: Int) -> Date {
        let expiry = Date().addingTimeInterval(TimeInterval(Rules.clampPass(minutes) * 60))
        UserDefaults.standard.set(expiry, forKey: key(app))
        return expiry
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
