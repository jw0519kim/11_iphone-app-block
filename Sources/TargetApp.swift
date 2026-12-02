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
    // After "Yes", the app stays open for exactly the time the user picks — there is no default.
    // Until then it can be left and reopened freely; once it's over, the next open is blocked.
    static let minPassMinutes = 1        // 1 min
    static let maxPassMinutes = 179      // 2 h 59 min

    static func clampPass(_ minutes: Int) -> Int {
        min(max(minutes, minPassMinutes), maxPassMinutes)
    }
}

/// 75 → "1 h 15 min", 5 → "5 min", 120 → "2 h"
func formatMinutes(_ minutes: Int) -> String {
    let h = minutes / 60, m = minutes % 60
    switch (h, m) {
    case (0, _): return "\(m) min"
    case (_, 0): return "\(h) h"
    default: return "\(h) h \(m) min"
    }
}

enum Settings {
    static let gameSchemeKey = "settings.gameScheme"
    static let shortcutNameKey = "settings.shortcutName"
    static let pauseOtherAudioKey = "settings.pauseOtherAudio"   // off by default (keeps your music playing)
}

/// Character count excluding spaces/newlines (prevents padding with spaces)
func meaningfulCharCount(_ text: String) -> Int {
    text.filter { !$0.isWhitespace }.count
}
