import SwiftUI

/// 기록 화면. 뒤로 가기·닫기·다른 탭이 없고,
/// 화면 하단의 '정말 앱을 여실건가요?' 카드의 [예]/[아니요]만이 출구다.
/// 두 버튼은 1분 경과 + 50자(공백 제외) 이상일 때만 활성화된다.
struct GateView: View {
    @EnvironmentObject private var store: GateStore
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var editorFocused: Bool

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        let app = store.target ?? .youtube

        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(app.displayName)을(를) 열려고 했어요")
                    .font(.subheadline).foregroundStyle(.secondary)
                Text("지금 어떤 기분이고,\n어떤 상황인가요?")
                    .font(.title2.bold())
            }

            ZStack(alignment: .topLeading) {
                TextEditor(text: $store.draft)
                    .focused($editorFocused)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                if store.draft.isEmpty {
                    Text("예) 과제가 막혀서 답답하다. 머리를 식히고 싶어서 습관처럼 눌렀다…")
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 13).padding(.vertical, 16)
                        .allowsHitTesting(false)
                }
            }
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
            .frame(maxHeight: .infinity)

            ConditionRow(
                done: store.timeSatisfied,
                label: store.timeSatisfied ? "1분 경과" : "남은 시간 \(store.remainingSeconds)초",
                progress: Double(store.elapsed) / Double(Rules.requiredSeconds))

            ConditionRow(
                done: store.textSatisfied,
                label: "\(store.charCount) / \(Rules.requiredChars)자 (공백 제외)",
                progress: Double(store.charCount) / Double(Rules.requiredChars))

            DecisionCard(enabled: store.canDecide,
                         onYes: { editorFocused = false; store.confirmOpen() },
                         onNo:  { editorFocused = false; store.decline() })
        }
        .padding()
        .onAppear {
            editorFocused = true
            store.becameActive()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active { store.becameActive() }
        }
        // foreground(active)일 때만 시간이 흐름
        .onReceive(ticker) { _ in
            if scenePhase == .active { store.tick() }
        }
        .interactiveDismissDisabled(true)
    }
}

/// 메모 화면 안에 항상 떠 있는 '정말 앱을 여실건가요?' 카드
private struct DecisionCard: View {
    let enabled: Bool
    let onYes: () -> Void
    let onNo: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Text("정말 앱을 여실건가요?")
                .font(.headline)
            if !enabled {
                Text("1분 이상, 50자 이상 쓰면 선택할 수 있어요")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Button(action: onNo) {
                    Text("아니요").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.bordered)

                Button(action: onYes) {
                    Text("예").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
            }
            .disabled(!enabled)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary))
        .opacity(enabled ? 1 : 0.6)
        .animation(.default, value: enabled)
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

/// '아니요'를 선택했을 때
struct ResistedView: View {
    @EnvironmentObject private var store: GateStore
    let app: TargetApp

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "leaf.fill").font(.system(size: 64)).foregroundStyle(.green)
            Text("잘 참았어요").font(.largeTitle.bold())
            Text("\(app.displayName) 대신 지금 할 일로 돌아가 볼까요?")
                .foregroundStyle(.secondary)
            Text("메모 앱 '앱 열기 전 메모' 폴더에 저장했어요.")
                .font(.footnote).foregroundStyle(.secondary)
            Spacer()
            Button("확인") { store.finishResisted() }
                .buttonStyle(.borderedProminent)
        }
        .padding()
    }
}
