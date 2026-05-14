import SwiftUI
import SwiftData

struct LatestTriageView: View {
    @Query(sort: \ThreadContextCard.lastTriaged, order: .reverse) private var cards: [ThreadContextCard]
    @State private var entry: EphemeralTriageResult?
    @State private var copiedDraftID: UUID?

    var body: some View {
        NavigationStack {
            Group {
                if let entry {
                    resultView(entry)
                } else {
                    emptyView
                }
            }
            .navigationTitle("Latest")
        }
        .onAppear { entry = EphemeralStore().load() }
    }

    private var emptyView: some View {
        ContentUnavailableView(
            "No recent triage",
            systemImage: "bubble.left.and.bubble.right",
            description: Text("Double-tap the back of your phone to triage a message thread.")
        )
    }

    private func resultView(_ entry: EphemeralTriageResult) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let mostRecent = cards.first,
                   abs(mostRecent.lastTriaged.timeIntervalSince(entry.timestamp)) < 60 {
                    NavigationLink {
                        ThreadDetailView(card: mostRecent)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "brain")
                            Text("Context: \(mostRecent.displayTitle)")
                                .font(.caption.weight(.semibold))
                            Text("(\(mostRecent.facts.count) facts, \(mostRecent.openLoops.count) open loops)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
                summaryCard(entry.result)
                draftsSection(entry.result.drafts)
                timestampFooter(entry.timestamp)
            }
            .padding()
        }
    }

    private func summaryCard(_ result: TriageResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("Summary", systemImage: "text.quote")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                urgencyBadge(result.urgency)
            }
            Text(result.summary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func urgencyBadge(_ urgency: UrgencyLevel) -> some View {
        let color: Color = urgency == .high ? .red : urgency == .medium ? .orange : .green
        return Text(urgency.rawValue.capitalized)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color)
            .clipShape(Capsule())
    }

    private func draftsSection(_ drafts: [DraftReply]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Suggested Replies")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            ForEach(drafts) { draft in
                draftCard(draft)
            }
        }
    }

    private func draftCard(_ draft: DraftReply) -> some View {
        let isCopied = copiedDraftID == draft.id
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(draft.style.capitalized)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    UIPasteboard.general.string = draft.text
                    let gen = UIImpactFeedbackGenerator(style: .medium)
                    gen.prepare(); gen.impactOccurred()
                    copiedDraftID = draft.id
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        if copiedDraftID == draft.id { copiedDraftID = nil }
                    }
                } label: {
                    Label(isCopied ? "Copied" : "Copy",
                          systemImage: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isCopied ? .green : .accentColor)
                }
                .buttonStyle(.borderless)
            }
            Text(draft.text)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isCopied ? Color.green.opacity(0.5) : Color.clear, lineWidth: 1.5)
        )
    }

    private func timestampFooter(_ date: Date) -> some View {
        Text("Triaged \(date.formatted(.relative(presentation: .named)))")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
