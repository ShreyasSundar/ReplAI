import SwiftUI
import SwiftData

struct ThreadsListView: View {
    @Query(sort: \ThreadContextCard.lastTriaged, order: .reverse) private var cards: [ThreadContextCard]
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                if filtered.isEmpty {
                    ContentUnavailableView(
                        "No threads yet",
                        systemImage: "bubble.left.and.bubble.right",
                        description: Text("Run ReplAI on a message screenshot to start building a thread card.")
                    )
                } else {
                    ForEach(filtered) { card in
                        NavigationLink {
                            ThreadDetailView(card: card)
                        } label: {
                            row(card)
                        }
                    }
                }
            }
            .navigationTitle("Threads")
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always))
        }
    }

    private var filtered: [ThreadContextCard] {
        let q = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return cards }
        return cards.filter { card in
            card.displayTitle.lowercased().contains(q)
                || card.participants.contains(where: { $0.lowercased().contains(q) })
        }
    }

    private func row(_ card: ThreadContextCard) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(card.displayTitle)
                .font(.body.weight(.semibold))
            HStack(spacing: 6) {
                Text(card.threadKind == .group ? "Group" : "1:1")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("•").font(.caption).foregroundStyle(.secondary)
                Text("\(card.facts.count) facts")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("•").font(.caption).foregroundStyle(.secondary)
                Text("\(card.openLoops.count) open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if card.threadKind == .group, !card.participants.isEmpty {
                Text(card.participants.joined(separator: ", "))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            Text("Triaged \(card.lastTriaged.formatted(.relative(presentation: .named)))")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}
