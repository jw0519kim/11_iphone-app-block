import AppIntents

// 단축어(Shortcuts) 앱에 노출되는 두 가지 동작.
// 자동화 구성:  [앱 열릴 때: YouTube]
//   1) MindGate: 통과 상태 확인 (앱 = YouTube)
//   2) 만약 (결과) 가 '거짓'이면 → MindGate: 기록 화면 열기 (앱 = YouTube)
// 통과권이 있으면 아무것도 하지 않으므로, '예' 선택 후 YouTube가 열릴 때 루프가 생기지 않는다.

/// 1) 통과권 확인 — 앱을 열지 않고 백그라운드에서 Bool만 반환
struct CheckPassIntent: AppIntent {
    static let title: LocalizedStringResource = "통과 상태 확인"
    static let description = IntentDescription("이 앱에 대해 '예'를 선택한 뒤 통과 시간이 남아 있으면 참(true)을 반환합니다.")

    @Parameter(title: "앱")
    var app: TargetApp

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$app) 통과 상태 확인")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: PassStore.isValid(app))
    }
}

/// 2) 기록 화면 열기 — MindGate를 앞으로 띄우고 세션 시작
struct OpenGateIntent: AppIntent {
    static let title: LocalizedStringResource = "기록 화면 열기"
    static let description = IntentDescription("MindGate를 열고 지금의 감정·상황을 기록하게 합니다.")
    static let openAppWhenRun: Bool = true

    @Parameter(title: "앱")
    var app: TargetApp

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$app) 기록 화면 열기")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        GateStore.shared.begin(app)
        return .result()
    }
}

/// 단축어 앱 검색에 바로 뜨도록 등록
struct MindGateShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckPassIntent(),
            phrases: ["\(.applicationName) 통과 상태 확인"],
            shortTitle: "통과 상태 확인",
            systemImageName: "checkmark.shield")
        AppShortcut(
            intent: OpenGateIntent(),
            phrases: ["\(.applicationName) 기록 화면 열기"],
            shortTitle: "기록 화면 열기",
            systemImageName: "square.and.pencil")
    }
}
