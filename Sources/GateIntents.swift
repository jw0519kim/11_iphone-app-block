import AppIntents

// Two actions exposed to the Shortcuts app.
// Automation setup:  [When YouTube is opened]
//   1) MindGate: Check Pass (App = YouTube)
//   2) If (result) is false → MindGate: Open Journal (App = YouTube)
// With a valid pass nothing happens, so opening YouTube after "Yes" doesn't loop.

/// 1) Check pass — runs in the background and only returns a Bool
struct CheckPassIntent: AppIntent {
    static let title: LocalizedStringResource = "Check Pass"
    static let description = IntentDescription("Returns true if you tapped \"Yes\" for this app and the pass time hasn't run out.")

    @Parameter(title: "App")
    var app: TargetApp

    static var parameterSummary: some ParameterSummary {
        Summary("Check pass for \(\.$app)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: PassStore.isValid(app))
    }
}

/// 2) Open journal — brings MindGate to the front and starts a session
struct OpenGateIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Journal"
    static let description = IntentDescription("Opens MindGate so you can write down how you feel and what's going on right now.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "App")
    var app: TargetApp

    static var parameterSummary: some ParameterSummary {
        Summary("Open journal for \(\.$app)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        GateStore.shared.begin(app)
        return .result()
    }
}

// Alarm setup: the "MindGate Save Note" shortcut asks for the alarm time and creates a Clock alarm.
// Automation:  [When any alarm goes off]
//   1) MindGate: Check Time's Up
//   2) If (result) is true → MindGate: Open Journal When Time's Up

/// 3) Alarm time for the pass that was just granted — used inside the Save Note shortcut
struct AlarmTimeIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Alarm Time"
    static let description = IntentDescription("Returns the time (HH:mm) to set an alarm for after \"Yes\". Empty if no alarm is needed.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        .result(value: PassStore.takePendingAlarmTime())
    }
}

/// 4) True only when a pass ran out just now — other alarms are ignored
struct CheckTimeUpIntent: AppIntent {
    static let title: LocalizedStringResource = "Check Time's Up"
    static let description = IntentDescription("Returns true if the open time for an app has just run out.")

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: PassStore.justExpired() != nil)
    }
}

/// 5) Brings MindGate to the front for the app whose time ran out
struct OpenExpiredGateIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Journal When Time's Up"
    static let description = IntentDescription("Opens the journal for the app whose open time just ran out.")
    static let openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        if let app = PassStore.justExpired() {
            PassStore.revoke(app)   // blocked from this moment on
            GateStore.shared.begin(app)
        }
        return .result()
    }
}

/// Register so the actions show up in Shortcuts search
struct MindGateShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckPassIntent(),
            phrases: ["\(.applicationName) check pass"],
            shortTitle: "Check Pass",
            systemImageName: "checkmark.shield")
        AppShortcut(
            intent: OpenGateIntent(),
            phrases: ["\(.applicationName) open journal"],
            shortTitle: "Open Journal",
            systemImageName: "square.and.pencil")
        AppShortcut(
            intent: AlarmTimeIntent(),
            phrases: ["\(.applicationName) get alarm time"],
            shortTitle: "Get Alarm Time",
            systemImageName: "alarm")
        AppShortcut(
            intent: CheckTimeUpIntent(),
            phrases: ["\(.applicationName) check time's up"],
            shortTitle: "Check Time's Up",
            systemImageName: "hourglass")
        AppShortcut(
            intent: OpenExpiredGateIntent(),
            phrases: ["\(.applicationName) open journal when time's up"],
            shortTitle: "Time's Up Journal",
            systemImageName: "lock")
    }
}
