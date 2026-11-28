import Foundation
import UIKit

/// 진행 중인 '기록 세션' 상태.
/// - 타이머는 앱이 화면 앞(foreground)에 있을 때만 흐른다 → 홈으로 나가서 1분을 때우는 꼼수 불가.
/// - 작성 중인 글/경과 시간은 저장되어, 나갔다가 다시 YouTube를 눌러 돌아와도 이어서 진행.
/// - 세션 중에는 AudioGuard로 YouTube/쇼츠 소리를 끊는다.
@MainActor
final class GateStore: ObservableObject {
    static let shared = GateStore()

    enum Phase: Equatable {
        case idle                 // 세션 없음 (홈 화면)
        case writing              // 기록 중
        case resisted(TargetApp)  // '아니요' 선택 후 격려 화면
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

    // MARK: - 조건

    var charCount: Int { meaningfulCharCount(draft) }
    var timeSatisfied: Bool { elapsed >= Rules.requiredSeconds }
    var textSatisfied: Bool { charCount >= Rules.requiredChars }
    /// 이 값이 true일 때만 '예/아니요' 버튼이 활성화됨
    var canDecide: Bool { timeSatisfied && textSatisfied }
    var remainingSeconds: Int { max(0, Rules.requiredSeconds - elapsed) }

    // MARK: - 세션 흐름

    /// 단축어 자동화(OpenGateIntent) 또는 URL(mindgate://gate?app=youtube)로 진입
    func begin(_ app: TargetApp) {
        if target == nil { elapsed = 0 }   // 쓰다 만 세션이 있으면 이어감
        target = app
        phase = .writing
        defaults.set(app.rawValue, forKey: K.target)
        AudioGuard.silenceOthers()
    }

    /// 화면이 다시 앞으로 올 때마다 호출 → 그 사이 다시 재생된 소리도 끊음
    func becameActive() {
        if phase == .writing { AudioGuard.silenceOthers() }
    }

    /// 1초마다 호출 (foreground일 때만)
    func tick() {
        guard phase == .writing, elapsed < Rules.requiredSeconds else { return }
        elapsed += 1
        defaults.set(elapsed, forKey: K.elapsed)
    }

    /// '예' → 통행권 발급 → 메모 앱에 저장(단축어) → 대상 앱 열기
    func confirmOpen() {
        guard canDecide, let app = target else { return }
        let entry = finish(app, .opened)
        PassStore.grant(app)
        phase = .idle

        guard let appURL = app.launchURL else {
            // 게임 스킴 미설정: 메모만 저장하고 MindGate로 복귀, 안내 표시
            infoMessage = "메모를 저장했어요. 홈 화면에서 \(app.displayName) 아이콘을 다시 눌러주세요. (\(Rules.passMinutes)분간 통과)"
            NotesExporter.save(entry, thenOpen: URL(string: "mindgate://")!) { [weak self] in
                self?.infoMessage = "메모 앱 저장에 실패했어요. 단축어 '\(NotesExporter.shortcutName)'이 있는지 확인해 주세요."
            }
            return
        }
        NotesExporter.save(entry, thenOpen: appURL) {
            // 단축어 실행 실패 → 기록은 MindGate 안에만 남기고 앱은 바로 연다
            UIApplication.shared.open(appURL)
        }
    }

    /// '아니요' → 메모 앱에 저장(단축어) → MindGate의 '잘 참았어요' 화면으로 복귀
    func decline() {
        guard canDecide, let app = target else { return }
        let entry = finish(app, .resisted)
        phase = .resisted(app)
        NotesExporter.save(entry, thenOpen: URL(string: "mindgate://")!) { [weak self] in
            self?.infoMessage = "메모 앱 저장에 실패했어요. 단축어 '\(NotesExporter.shortcutName)'이 있는지 확인해 주세요. (MindGate 안에는 저장됨)"
        }
    }

    func finishResisted() { phase = .idle }

    func handleCallback(_ url: URL) {
        switch url.host {
        case "notes-error":
            infoMessage = "메모 앱 저장 중 단축어 오류가 났어요. (MindGate 안에는 저장됨)"
        case "notes-cancel":
            infoMessage = "메모 앱 저장이 취소됐어요. (MindGate 안에는 저장됨)"
        default: break
        }
    }

    // MARK: - 내부

    /// 앱 내부 기록에도 백업 저장 후 세션 정리
    private func finish(_ app: TargetApp, _ decision: JournalEntry.Decision) -> JournalEntry {
        let entry = JournalEntry(
            date: Date(), app: app,
            text: draft.trimmingCharacters(in: .whitespacesAndNewlines),
            secondsSpent: elapsed, decision: decision)
        JournalStore.shared.add(entry)
        clearSession()
        AudioGuard.release()   // notifyOthers 없이 해제 → YouTube가 저절로 재생되지 않음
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

    /// 앱이 강제 종료됐다가 다시 켜져도 세션 복원 → 앱 스위처에서 밀어 꺼도 소용없음
    private func restore() {
        guard let raw = defaults.string(forKey: K.target),
              let app = TargetApp(rawValue: raw) else { return }
        target = app
        draft = defaults.string(forKey: K.draft) ?? ""
        elapsed = defaults.integer(forKey: K.elapsed)
        phase = .writing
    }
}
