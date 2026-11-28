import Foundation

struct JournalEntry: Codable, Identifiable {
    enum Decision: String, Codable {
        case opened    // '예' → 앱을 열었음
        case resisted  // '아니요' → 참았음
    }

    var id = UUID()
    var date: Date
    var app: TargetApp
    var text: String
    var secondsSpent: Int
    var decision: Decision
}

/// 기록을 Documents/journal.json 에 저장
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
