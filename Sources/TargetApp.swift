import AppIntents
import Foundation

/// Apps to intercept. Declared as AppEnum so it can be picked as a parameter in Shortcuts automations.
enum TargetApp: String, AppEnum, CaseIterable, Codable, Identifiable {
    case youtube
    case instagram
    case game

    var id: String { rawValue }

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Target App"
    static let caseDisplayRepresentations: [TargetApp: DisplayRepresentation] = [
        .youtube: "YouTube",
        .instagram: "Instagram",
        .game: "Game",
    ]

    var displayName: String {
        switch self {
        case .youtube: return "YouTube"
        case .instagram: return "Instagram"
        case .game: return "Game"
        }
    }

    /// URL scheme used to launch the real app after tapping "Yes".
    /// Game schemes differ per game, so the user enters one in Settings (nil if empty).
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

/// Rules
enum Rules {
    static let requiredSeconds = 60      // minimum 1 minute
    static let requiredChars = 50        // minimum 50 characters (excluding whitespace)
    static let passMinutes = 10          // after "Yes", don't intercept this app again for this long
}

enum Settings {
    static let gameSchemeKey = "settings.gameScheme"
    static let shortcutNameKey = "settings.shortcutName"
}

/// Character count excluding spaces/newlines (prevents padding with spaces)
func meaningfulCharCount(_ text: String) -> Int {
    text.filter { !$0.isWhitespace }.count
}
