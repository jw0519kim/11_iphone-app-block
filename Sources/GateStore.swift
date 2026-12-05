import Foundation
import UIKit

/// State of the current journaling session.
/// - The timer only runs while the app is in the foreground → you can't wait out the minute on the home screen.
///   It lives here (not in the view) and counts real wall-clock time, so typing never pauses it.
/// - Draft text and elapsed time are persisted, so leaving and tapping YouTube again resumes the session.
/// - AudioGuard (opt-in, off by default) can pause other audio while the session is active.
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

    /// How long the app stays open after "Yes" — chosen fresh every time, nothing preselected.
    @Published private(set) var openHours: Int?
    @Published private(set) var openMins: Int?

    private let defaults = UserDefaults.standard

    // Foreground-only stopwatch
    private var ticker: Timer?
    private var lastTick: Date?
    private var carry: TimeInterval = 0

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
    /// 1 min / 50 chars met → the time picker appears.
    var canOpen: Bool { timeSatisfied && textSatisfied }
    /// The chosen open time, or nil while nothing (or 0 h 0 min) has been picked.
    var openMinutes: Int? {
        guard openHours != nil || openMins != nil else { return nil }
        let total = (openHours ?? 0) * 60 + (openMins ?? 0)
        return (Rules.minPassMinutes...Rules.maxPassMinutes).contains(total) ? total : nil
    }
    /// "Yes" is enabled only when this is true. "No" is always enabled.
    var canConfirm: Bool { canOpen && openMinutes != nil }

    func setOpenHours(_ h: Int) { openHours = h }
    func setOpenMins(_ m: Int) { openMins = m }
    var remainingSeconds: Int { max(0, Rules.requiredSeconds - elapsed) }

    // MARK: - Session flow

    /// Entered from the Shortcuts automation (OpenGateIntent) or URL (mindgate://gate?app=youtube)
    func begin(_ app: TargetApp) {
        PassExpiryNotifier.cancel(app)   // we're at the gate now; stop the "time's up" reminders
        if !PassStore.isValid(app) { PassStore.revoke(app) }   // so a late alarm doesn't reopen the journal
        if target == nil { elapsed = 0 }   // resume an unfinished session if there is one
        target = app
        phase = .writing
        defaults.set(app.rawValue, forKey: K.target)
        AudioGuard.silenceOthers()
    }

    /// Called by the journal screen when it comes to the front (true) or leaves it (false).
    /// The clock only runs in between, so waiting on the Home Screen doesn't count.
    func setForeground(_ active: Bool) {
        if active, phase == .writing {
            AudioGuard.silenceOthers()   // no-op unless "Pause other audio" is on
            guard ticker == nil else { return }
            lastTick = Date()
            let t = Timer(timeInterval: 0.25, repeats: true) { _ in
                Task { @MainActor in GateStore.shared.advanceClock() }
            }
            RunLoop.main.add(t, forMode: .common)   // keeps firing while typing/scrolling
            ticker = t
        } else {
            advanceClock()
            stopClock()
        }
    }

    /// Adds the real time since the last tick to `elapsed`.
    private func advanceClock() {
        guard let last = lastTick else { return }
        let now = Date()
        // Cap each step: if the app was suspended without us noticing, that time doesn't count.
        carry += min(max(now.timeIntervalSince(last), 0), 2)
        lastTick = now
        let whole = Int(carry)
        guard whole > 0 else { return }
        carry -= Double(whole)
        guard phase == .writing, elapsed < Rules.requiredSeconds else { return }
        elapsed = min(Rules.requiredSeconds, elapsed + whole)
        defaults.set(elapsed, forKey: K.elapsed)
    }

    private func stopClock() {
        ticker?.invalidate()
        ticker = nil
        lastTick = nil
        carry = 0
    }

    /// "Yes" → grant a pass for the chosen time → save to Notes (via shortcut) → open the target app.
    /// While the pass is valid the app opens directly (even after quitting and relaunching it);
    /// when it runs out, a notification brings the user back to the journal.
    func confirmOpen() {
        guard canConfirm, let app = target, let minutes = openMinutes else { return }
        let entry = finish(app, .opened)
        let expiry = PassStore.grant(app, minutes: minutes)
        PassExpiryNotifier.schedule(app, at: expiry, minutes: minutes)

        guard let appURL = app.launchURL else {
            // No game URL scheme set: save the note, return to MindGate, show a hint
            infoMessage = "Note saved. Tap the \(app.displayName) icon on your Home Screen again. (Open for \(formatMinutes(minutes)))"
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
        stopClock()
        clearSession()
        phase = .idle
        AudioGuard.release()   // only does something if AudioGuard was turned on
        return entry
    }

    private func clearSession() {
        openHours = nil
        openMins = nil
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
