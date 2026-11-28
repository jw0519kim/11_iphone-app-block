import Foundation

struct JournalEntry: Codable, Identifiable {
    enum Decision: String, Codable {
        case opened    // "Yes" → opened the app
        case resisted  // "No" → did not open
    }

    var id = UUID()
    var date: Date
    var app: TargetApp
    var text: String
    var secondsSpent: Int
    var decision: Decision
}

/// In-app backup of entries, stored at Documents/journal.json
@MainActor
final class JournalStore: ObservableObject {
    static let shared = JournalStore()

    @Published private(set) var entries: [JournalEntry] = []

    private let url: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("journal.json")

    private init() { load() }

    func add(_ entry: JournalEntry) {
        entries.insert(entry, at: 0)
        persist()
    }

    func delete(at offsets: IndexSet) {
        entries.remove(atOffsets: offsets)
        persist()
    }

    private func load() {
        guard let data = try? Data(contentsOf: url) else { return }
        entries = (try? JSONDecoder().decode([JournalEntry].self, from: data)) ?? []
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }
}
