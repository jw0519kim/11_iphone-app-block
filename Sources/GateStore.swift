import Foundation
import UIKit

/// State of the current journaling session.
/// - The timer only runs while the app is in the foreground → you can't wait out the minute on the home screen.
/// - Draft text and elapsed time are persisted, so leaving and tapping YouTube again resumes the session.
/// - AudioGuard silences YouTube/Shorts while the session is active.
@MainActor
final class GateStore: ObservableObject {
    static let shared = GateStore()

    enum Phase: Equatable {
        case idle      // no session (home screen)
        case writing   // journaling
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var target: TargetApp?
    @Published private(set) var elapsed: Int = 0
    @Published var infoMessage: String?

    @Published var draft: String = "" {
        didSet { defaults.set(draft, forKey: K.draft) }
    }

    private let defaults = UserDefaults.standard

    private enum K {
        static let target = "session.target"
        static let draft = "session.draft"
        static let elapsed = "session.elapsed"
    }

    private init() { restore() }

    // MARK: - Conditions

    var charCount: Int { meaningfulCharCount(draft) }
    var timeSatisfied: Bool { elapsed >= Rules.requiredSeconds }
    var textSatisfied: Bool { charCount >= Rules.requiredChars }
    /// "Yes" is enabled only when this is true. "No" is always enabled.
    var canOpen: Bool { timeSatisfied && textSatisfied }
    var remainingSeconds: Int { max(0, Rules.requiredSeconds - elapsed) }

    // MARK: - Session flow

    /// Entered from the Shortcuts automation (OpenGateIntent) or URL (mindgate://gate?app=youtube)
    func begin(_ app: TargetApp) {
        if target == nil { elapsed = 0 }   // resume an unfinished session if there is one
        target = app
        phase = .writing
        defaults.set(app.rawValue, forKey: K.target)
        AudioGuard.silenceOthers()
    }

    /// Called whenever the screen comes back to the front → silences anything that started playing again
    func becameActive() {
        if phase == .writing { AudioGuard.silenceOthers() }
    }

    /// Called every second (foreground only)
    func tick() {
        guard phase == .writing, elapsed < Rules.requiredSeconds else { return }
        elapsed += 1
        defaults.set(elapsed, forKey: K.elapsed)
    }

    /// "Yes" → grant pass → save to Notes (via shortcut) → open the target app
    func confirmOpen() {
        guard canOpen, let app = target else { return }
        let entry = finish(app, .opened)
        PassStore.grant(app)

        guard let appURL = app.launchURL else {
            // No game URL scheme set: save the note, return to MindGate, show a hint
            infoMessage = "Note saved. Tap the \(app.displayName) icon on your Home Screen again. (Pass valid for \(Rules.passMinutes) min)"
            NotesExporter.save(entry, thenOpen: URL(string: "mindgate://")!) { [weak self] in
                self?.infoMessage = "Couldn't save to Notes. Make sure the shortcut \"\(NotesExporter.shortcutName)\" exists."
            }
            return
        }
        NotesExporter.save(entry, thenOpen: appURL) {
            // Shortcut failed to launch → entry stays in MindGate only; open the app directly
            UIApplication.shared.open(appURL)
        }
    }

    /// "No" → always available, even before 1 min / 50 chars.
    /// If something was written, save it to Notes (via shortcut); then return to MindGate's home.
    func decline() {
        guard let app = target else { return }
        let hasText = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let entry = finish(app, .resisted)
        guard hasText else { return }
        NotesExporter.save(entry, thenOpen: URL(string: "mindgate://")!) { [weak self] in
            self?.infoMessage = "Couldn't save to Notes. Make sure the shortcut \"\(NotesExporter.shortcutName)\" exists. (Saved inside MindGate)"
        }
    }

    func handleCallback(_ url: URL) {
        switch url.host {
        case "notes-error":
            infoMessage = "The shortcut failed while saving to Notes. (Saved inside MindGate)"
        case "notes-cancel":
            infoMessage = "Saving to Notes was cancelled. (Saved inside MindGate)"
        default: break
        }
    }

    // MARK: - Internal

    /// Back up the entry in-app, end the session, release audio
    private func finish(_ app: TargetApp, _ decision: JournalEntry.Decision) -> JournalEntry {
        let entry = JournalEntry(
            date: Date(), app: app,
            text: draft.trimmingCharacters(in: .whitespacesAndNewlines),
            secondsSpent: elapsed, decision: decision)
        if !entry.text.isEmpty { JournalStore.shared.add(entry) }
        clearSession()
        phase = .idle
        AudioGuard.release()   // released without notifyOthers → YouTube won't auto-resume
        return entry
    }

    private func clearSession() {
        target = nil
        elapsed = 0
        draft = ""
        defaults.removeObject(forKey: K.target)
        defaults.removeObject(forKey: K.draft)
        defaults.removeObject(forKey: K.elapsed)
    }

    /// Restore the session even after a force-quit → swiping the app away doesn't help
    private func restore() {
        guard let raw = defaults.string(forKey: K.target),
              let app = TargetApp(rawValue: raw) else { return }
        target = app
        draft = defaults.string(forKey: K.draft) ?? ""
        elapsed = defaults.integer(forKey: K.elapsed)
        phase = .writing
    }
}
