import SwiftUI
import UserNotifications

@main
struct MindGateApp: App {
    @StateObject private var gate = GateStore.shared
    @StateObject private var journal = JournalStore.shared

    init() {
        // Must be set before launch finishes so a tapped "Time's up" notification is delivered
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(gate)
                .environmentObject(journal)
                .task { PassExpiryNotifier.requestAuthorization() }
                // Alternate entry: Shortcuts "Open URL" action with mindgate://gate?app=youtube
                .onOpenURL { url in
                    guard url.scheme == "mindgate" else { return }
                    // Callbacks returning from the Save Note shortcut: mindgate://, mindgate://notes-error, ...
                    if url.host != "gate" { gate.handleCallback(url); return }
                    guard let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                            .queryItems?.first(where: { $0.name == "app" })?.value,
                          let app = TargetApp(rawValue: raw) else { return }
                    gate.begin(app)
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var gate: GateStore

    var body: some View {
        Group {
            switch gate.phase {
            case .writing: GateView()
            case .idle: HomeView()
            }
        }
        .animation(.default, value: gate.phase)
        .alert("Notice", isPresented: Binding(
            get: { gate.infoMessage != nil },
            set: { if !$0 { gate.infoMessage = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(gate.infoMessage ?? "")
        }
    }
}
