import SwiftUI

/// Journaling screen. No back/close button or other tabs —
/// the only way out is the "Do you really want to open the app?" card at the bottom.
/// "No" is always enabled; "Yes" is enabled only after 1 min + 50 chars (excluding whitespace).
struct GateView: View {
    @EnvironmentObject private var store: GateStore
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var editorFocused: Bool

    var body: some View {
        let app = store.target ?? .youtube

        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("You were about to open \(app.displayName)")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text("How are you feeling,\nand what's going on right now?")
                    .font(.title2.bold())
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $store.draft)
                    .focused($editorFocused)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                if store.draft.isEmpty {
                    Text("e.g. Stuck on my assignment and frustrated. Wanted a break, so I tapped it out of habit…")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 13).padding(.vertical, 16)
                        .allowsHitTesting(false)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
            .frame(maxHeight: .infinity)

            ConditionRow(
                done: store.timeSatisfied,
                label: store.timeSatisfied ? "1 minute passed" : "\(store.remainingSeconds)s left",
                progress: Double(store.elapsed) / Double(Rules.requiredSeconds))

            ConditionRow(
                done: store.textSatisfied,
                label: "\(store.charCount) / \(Rules.requiredChars) characters (excluding spaces)",
                progress: Double(store.charCount) / Double(Rules.requiredChars))

            DecisionCard(yesEnabled: store.canOpen,
                         minutes: $store.openMinutes,
                         onYes: { editorFocused = false; store.confirmOpen() },
                         onNo:  { editorFocused = false; store.decline() })
        }
        .padding()
        // iPad: keep the writing area at a readable width, centered
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        // time only runs while in the foreground (active); the clock itself lives in GateStore
        .onAppear {
            editorFocused = true
            store.setForeground(scenePhase == .active)
        }
        .onDisappear { store.setForeground(false) }
        .onChange(of: scenePhase) { _, newPhase in
            store.setForeground(newPhase == .active)
        }
        .interactiveDismissDisabled(true)
    }
}

/// "Do you really want to open the app?" card, always visible on the journal screen
private struct DecisionCard: View {
    let yesEnabled: Bool
    @Binding var minutes: Int
    let onYes: () -> Void
    let onNo: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text("Do you really want to open the app?")
                .font(.headline)
            if !yesEnabled {
                Text("\"Yes\" unlocks after 1 minute and 50 characters")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                DurationPicker(minutes: $minutes)
            }
            HStack(spacing: 12) {
                Button(action: onNo) {
                    Text("No").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered)

                Button(action: onYes) {
                    Text(yesEnabled ? "Yes, for \(formatMinutes(minutes))" : "Yes").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!yesEnabled)
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
        .animation(.default, value: yesEnabled)
    }
}

/// "Open for [h] [min]" — 1 min … 2 h 59 min, in 1-minute steps
private struct DurationPicker: View {
    @Binding var minutes: Int

    private var hours: Binding<Int> {
        Binding(get: { minutes / 60 },
                set: { minutes = Rules.clampPass($0 * 60 + minutes % 60) })
    }
    private var mins: Binding<Int> {
        Binding(get: { minutes % 60 },
                set: { minutes = Rules.clampPass((minutes / 60) * 60 + $0) })
    }

    var body: some View {
        HStack(spacing: 6) {
            Text("Open for").font(.subheadline)
            Picker("Hours", selection: hours) {
                ForEach(0...(Rules.maxPassMinutes / 60), id: \.self) { Text("\($0) h").tag($0) }
            }
            Picker("Minutes", selection: mins) {
                ForEach(0..<60, id: \.self) { m in
                    Text("\(m) min").tag(m)
                        .disabled(minutes / 60 == 0 && m == 0)   // total must be ≥ 1 min
                }
            }
        }
        .pickerStyle(.menu)
        .font(.subheadline.monospacedDigit())
    }
}

private struct ConditionRow: View {
    let done: Bool
    let label: String
    let progress: Double

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(done ? .green : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(label).font(.footnote.monospacedDigit())
                ProgressView(value: min(progress, 1))
                    .tint(done ? .green : .accentColor)
            }
        }
    }
}
