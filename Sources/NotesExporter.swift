import Foundation
import UIKit

/// Saves entries to the Apple Notes app.
///
/// iOS gives third-party apps no API to write into Notes, so we run a user-made shortcut
/// ("MindGate Save Note") via x-callback-url; its [Create Note] action puts the note in
/// the chosen folder (e.g. "Before Opening Apps").
///
/// Notes uses the first line of the body as the title, so the first line is "date time app".
/// When the shortcut finishes it opens the x-success URL → the target app on "Yes", MindGate on "No".
enum NotesExporter {

    static let defaultShortcutName = "MindGate Save Note"

    static var shortcutName: String {
        let v = UserDefaults.standard.string(forKey: Settings.shortcutNameKey)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return v.isEmpty ? defaultShortcutName : v
    }

    /// e.g. "2026-11-28 14:05 YouTube"
    static func title(date: Date, app: TargetApp) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return "\(f.string(from: date)) \(app.displayName)"
    }

    static func body(for entry: JournalEntry) -> String {
        let decision = entry.decision == .opened ? "Opened" : "Did not open"
        return """
        \(title(date: entry.date, app: entry.app))

        \(entry.text)

        ─────
        Decision: \(decision) · Time spent: \(entry.secondsSpent)s
        """
    }

    /// Shortcut run URL. Goes to `next` on success.
    static func runURL(text: String, next: URL) -> URL? {
        let base = "shortcuts://x-callback-url/run-shortcut"
        let q = [
            "name": shortcutName,
            "input": "text",
            "text": text,
            "x-success": next.absoluteString,
            "x-cancel": "mindgate://notes-cancel",
            "x-error": "mindgate://notes-error",
        ]
        // URLComponents doesn't encode &, =, + so the body could get cut off — encode everything manually
        let query = q.map { "\($0.key)=\(encode($0.value))" }.joined(separator: "&")
        return URL(string: "\(base)?\(query)")
    }

    private static func encode(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    /// Save to Notes, then go to `next`. If the shortcut can't be launched at all, call `onFailure`.
    @MainActor
    static func save(_ entry: JournalEntry, thenOpen next: URL, onFailure: @escaping @MainActor () -> Void) {
        guard let url = runURL(text: body(for: entry), next: next) else { onFailure(); return }
        UIApplication.shared.open(url) { ok in
            guard !ok else { return }
            Task { @MainActor in onFailure() }
        }
    }
}
