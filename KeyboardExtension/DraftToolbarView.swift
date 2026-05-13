import SwiftUI

struct DraftPickerView: View {
    let onInsert: (String) -> Void
    let onDismiss: () -> Void

    private enum PickerState {
        case loading, noAccess, empty, loaded([DraftReply])
    }

    @State private var pickerState: PickerState = .loading

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .background(Color(.systemBackground))
        .task { loadDrafts() }
    }

    private var header: some View {
        HStack {
            Text("ReplAI")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button(action: onDismiss) {
                Image(systemName: "keyboard.chevron.compact.down")
                    .font(.system(size: 16))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var content: some View {
        switch pickerState {
        case .loading:
            Spacer()
        case .noAccess:
            infoText("Enable Full Access in Settings → General → Keyboard → ReplAI")
        case .empty:
            infoText("Run ReplAI on a screenshot to get suggestions")
        case .loaded(let drafts):
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(drafts) { draft in
                        Button {
                            onInsert(draft.text)
                        } label: {
                            HStack(spacing: 8) {
                                Text(draft.style.capitalized)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(Color.accentColor)
                                    .clipShape(Capsule())
                                Text(draft.text)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(2)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
    }

    private func infoText(_ message: String) -> some View {
        Text(message)
            .font(.caption)
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func loadDrafts() {
        let hasFullAccess = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI") != nil
        guard hasFullAccess else {
            pickerState = .noAccess
            return
        }
        // UserDefaults is memory-backed; JSONDecoder on ~100 bytes is negligible on main actor
        let drafts = EphemeralStore().load()?.result.drafts ?? []
        pickerState = drafts.isEmpty ? .empty : .loaded(drafts)
    }
}
