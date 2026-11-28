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
    }
}
