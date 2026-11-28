import SwiftUI

/// 세션이 없을 때 보이는 화면: 지난 기록 + 설정
struct HomeView: View {
    @EnvironmentObject private var journal: JournalStore
    @AppStorage(Settings.gameSchemeKey) private var gameScheme = ""
    @AppStorage(Settings.shortcutNameKey) private var shortcutName = ""

    var body: some View {
        NavigationStack {
            List {
                Section("요약") {
                    let resisted = journal.entries.filter { $0.decision == .resisted }.count
                    LabeledContent("전체 기록", value: "\(journal.entries.count)")
                    LabeledContent("참은 횟수", value: "\(resisted)")
                }

                Section("지난 기록") {
                    if journal.entries.isEmpty {
                        Text("아직 기록이 없어요").foregroundStyle(.secondary)
                    }
                    ForEach(journal.entries) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(e.app.displayName).font(.caption.bold())
                                Text(e.decision == .opened ? "열었음" : "참았음")
                                    .font(.caption)
                                    .foregroundStyle(e.decision == .opened ? .orange : .green)
                                Spacer()
                                Text(e.date, format: .dateTime.month().day().hour().minute())
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Text(e.text).font(.body)
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { journal.delete(at: $0) }
                }

                Section {
                    TextField(NotesExporter.defaultShortcutName, text: $shortcutName)
                        .autocorrectionDisabled()
                } header: {
                    Text("메모 저장 단축어 이름")
                } footer: {
                    Text("메모 앱 폴더 이름('앱 열기 전 메모')은 이 단축어의 [메모 생성] 액션에서 바꿀 수 있어요.")
                }

                Section {
                    TextField("예: supercell-clashroyale", text: $gameScheme)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("게임 URL 스킴 (선택)")
                } footer: {
                    Text("비워두면 '예' 선택 후 홈 화면에서 게임 아이콘을 다시 누르면 \(Rules.passMinutes)분간 그대로 열립니다.")
                }
            }
            .navigationTitle("MindGate")
        }
    }
}
