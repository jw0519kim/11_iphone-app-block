import SwiftUI

/// Shown when there's no session: past entries + settings
struct HomeView: View {
    @EnvironmentObject private var journal: JournalStore
    @AppStorage(Settings.gameSchemeKey) private var gameScheme = ""
    @AppStorage(Settings.shortcutNameKey) private var shortcutName = ""
    @AppStorage(Settings.pauseOtherAudioKey) private var pauseOtherAudio = false

    var body: some View {
        NavigationStack {
            List {
                Section("Summary") {
                    let resisted = journal.entries.filter { $0.decision == .resisted }.count
                    LabeledContent("Total entries", value: "\(journal.entries.count)")
                    LabeledContent("Times not opened", value: "\(resisted)")
                }

                Section("Open now") {
                    // Refresh so an expired pass disappears without reopening the screen
                    TimelineView(.periodic(from: .now, by: 15)) { context in
                        let open = TargetApp.allCases.filter { PassStore.expiry($0) != nil }
                        if open.isEmpty {
                            Text("Nothing is open — every app goes through MindGate")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(open) { app in
                            if let until = PassStore.expiry(app) {
                                let left = max(1, Int((until.timeIntervalSince(context.date) / 60).rounded(.up)))
                                LabeledContent(app.displayName) {
                                    Text("until \(until, format: .dateTime.hour().minute()) · \(formatMinutes(left)) left")
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                }

                Section("Past entries") {
                    if journal.entries.isEmpty {
                        Text("No entries yet").foregroundStyle(.secondary)
                    }
                    ForEach(journal.entries) { e in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(e.app.displayName).font(.caption.bold())
                                Text(e.decision == .opened ? "Opened" : "Did not open")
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
                    Toggle("Pause other audio while writing", isOn: $pauseOtherAudio)
                } header: {
                    Text("Audio")
                } footer: {
                    Text("Off: your music keeps playing (recommended). On: YouTube Premium background play is stopped too, but iOS can't single out YouTube — your music on headphones will also stop and won't resume by itself.")
                }

                Section {
                    TextField(NotesExporter.defaultShortcutName, text: $shortcutName)
                        .autocorrectionDisabled()
                } header: {
                    Text("Save-to-Notes shortcut name")
                } footer: {
                    Text("Change the Notes folder in this shortcut's [Create Note] action.")
                }

                Section {
                    TextField("e.g. supercell-clashroyale", text: $gameScheme)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Game URL scheme (optional)")
                } footer: {
                    Text("If left empty, after tapping \"Yes\" tap the game icon on your Home Screen again — it stays open for the time you chose.")
                }
            }
            .navigationTitle("MindGate")
        }
    }
}
