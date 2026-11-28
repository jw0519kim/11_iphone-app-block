import AppIntents
import Foundation

/// 가로챌 대상 앱. Shortcuts(단축어) 자동화에서 파라미터로 선택할 수 있도록 AppEnum으로 선언.
enum TargetApp: String, AppEnum, CaseIterable, Codable, Identifiable {
    case youtube
    case instagram
    case game

    var id: String { rawValue }

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "대상 앱"
    static let caseDisplayRepresentations: [TargetApp: DisplayRepresentation] = [
        .youtube: "YouTube",
        .instagram: "Instagram",
        .game: "게임",
    ]

    var displayName: String {
        switch self {
        case .youtube: return "YouTube"
        case .instagram: return "Instagram"
        case .game: return "게임"
        }
    }

    /// '예'를 눌렀을 때 실제 앱을 여는 URL 스킴.
    /// 게임은 앱마다 스킴이 달라 설정 화면에서 사용자가 입력한다(없으면 nil).
    var launchURL: URL? {
        switch self {
        case .youtube: return URL(string: "youtube://")
        case .instagram: return URL(string: "instagram://")
        case .game:
            let scheme = UserDefaults.standard.string(forKey: Settings.gameSchemeKey) ?? ""
            let trimmed = scheme.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { return nil }
            return URL(string: trimmed.contains("://") ? trimmed : "\(trimmed)://")
        }
    }
}

/// 규칙 상수
enum Rules {
    static let requiredSeconds = 60      // 최소 1분
    static let requiredChars = 50        // 최소 50자 (공백·줄바꿈 제외)
    static let passMinutes = 10          // '예' 선택 후 재차 가로채지 않는 시간
}

enum Settings {
    static let gameSchemeKey = "settings.gameScheme"
    static let shortcutNameKey = "settings.shortcutName"
}

/// 공백/줄바꿈을 뺀 글자 수 (스페이스로 50자를 채우는 꼼수 방지)
func meaningfulCharCount(_ text: String) -> Int {
    text.filter { !$0.isWhitespace }.count
}
