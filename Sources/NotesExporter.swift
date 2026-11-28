import Foundation
import UIKit

/// Apple 메모(Notes) 앱에 저장.
///
/// iOS는 서드파티 앱이 메모 앱에 직접 쓰는 API를 제공하지 않는다.
/// 그래서 사용자가 한 번 만들어 둔 단축어("MindGate 메모 저장")를 x-callback-url로 실행해
/// 단축어의 [메모 생성] 액션이 지정 폴더("앱 열기 전 메모")에 노트를 만들게 한다.
///
/// 메모 앱은 본문의 첫 줄을 노트 제목으로 쓰므로, 첫 줄에 "날짜 시간 앱이름"을 넣는다.
/// 단축어가 끝나면 x-success URL로 이동 → '예'면 youtube:// 등 대상 앱, '아니요'면 MindGate로 복귀.
enum NotesExporter {

    static let defaultShortcutName = "MindGate 메모 저장"

    static var shortcutName: String {
        let v = UserDefaults.standard.string(forKey: Settings.shortcutNameKey)?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return v.isEmpty ? defaultShortcutName : v
    }

    /// 예: "2026-11-28 14:05 YouTube"
    static func title(date: Date, app: TargetApp) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return "\(f.string(from: date)) \(app.displayName)"
    }

    static func body(for entry: JournalEntry) -> String {
        let decision = entry.decision == .opened ? "열었음" : "참았음"
        return """
        \(title(date: entry.date, app: entry.app))

        \(entry.text)

        ─────
        결정: \(decision) · 작성 시간: \(entry.secondsSpent)초
        """
    }

    /// 단축어 실행 URL. 성공 시 `next`로 이동.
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
        // URLComponents는 &, =, + 를 인코딩하지 않아 본문이 잘릴 수 있으므로 직접 전부 인코딩
        let query = q.map { "\($0.key)=\(encode($0.value))" }.joined(separator: "&")
        return URL(string: "\(base)?\(query)")
    }

    private static func encode(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    /// 메모 저장 후 `next`로 이동. 단축어 실행 자체가 실패하면 `next`를 바로 연다.
    @MainActor
    static func save(_ entry: JournalEntry, thenOpen next: URL, onFailure: @escaping @MainActor () -> Void) {
        guard let url = runURL(text: body(for: entry), next: next) else { onFailure(); return }
        UIApplication.shared.open(url) { ok in
            guard !ok else { return }
            Task { @MainActor in onFailure() }
        }
    }
}
