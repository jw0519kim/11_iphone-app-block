import SwiftUI

@main
struct MindGateApp: App {
    @StateObject private var gate = GateStore.shared
    @StateObject private var journal = JournalStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(gate)
                .environmentObject(journal)
                // 대체 진입 경로: 단축어의 'URL 열기' 액션으로 mindgate://gate?app=youtube
                .onOpenURL { url in
                    guard url.scheme == "mindgate" else { return }
                    // 단축어(메모 저장)에서 돌아오는 콜백: mindgate://, mindgate://notes-error 등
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
            case .resisted(let app): ResistedView(app: app)
            case .idle: HomeView()
            }
        }
        .animation(.default, value: gate.phase)
        .alert("안내", isPresented: Binding(
            get: { gate.infoMessage != nil },
            set: { if !$0 { gate.infoMessage = nil } })
        ) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(gate.infoMessage ?? "")
        }
    }
}
