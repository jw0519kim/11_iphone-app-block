import Foundation

/// '예'를 선택한 앱에 일정 시간 통행권(pass)을 준다.
/// 단축어 자동화는 YouTube가 열릴 때마다 실행되므로, 통행권이 없으면
/// MindGate → YouTube → 다시 MindGate ... 무한 루프가 생긴다. 이를 막는 장치.
/// UserDefaults는 스레드 안전하므로 App Intent(백그라운드)에서도 바로 호출 가능.
enum PassStore {
    private static func key(_ app: TargetApp) -> String { "pass.\(app.rawValue)" }

    static func grant(_ app: TargetApp, minutes: Int = Rules.passMinutes) {
        let expiry = Date().addingTimeInterval(TimeInterval(minutes * 60))
        UserDefaults.standard.set(expiry, forKey: key(app))
    }

    static func isValid(_ app: TargetApp) -> Bool {
        guard let expiry = UserDefaults.standard.object(forKey: key(app)) as? Date else { return false }
        return expiry > Date()
    }

    static func expiry(_ app: TargetApp) -> Date? {
        guard let d = UserDefaults.standard.object(forKey: key(app)) as? Date, d > Date() else { return nil }
        return d
    }

    static func revoke(_ app: TargetApp) {
        UserDefaults.standard.removeObject(forKey: key(app))
    }
}
