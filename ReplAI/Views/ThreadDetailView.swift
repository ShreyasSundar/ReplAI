import SwiftUI
import SwiftData

struct ThreadDetailView: View {
    @Bindable var card: ThreadContextCard
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var newFact = ""
    @State private var newLoop = ""
    @State private var newTopic = ""
    @State private var confirmDelete = false

    var body: some View {
        List {
            factsSection
            loopsSection
            topicsSection
            notesSection
            footerSection
        }
        .navigationTitle(card.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .alert("Delete thread card?", isPresented: $confirmDelete) {
            Button("Delete", role: .destructive) { deleteCard() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("ReplAI will lose all stored context for this thread.")
        }
        .onDisappear { persistAndMirror() }
    }

    private func persistAndMirror() {
        try? context.save()
        let all = (try? context.fetch(FetchDescriptor<ThreadContextCard>())) ?? []
        ProfileService().mirrorThreadCardsToAppGroup(all)
    }

    private var factsSection: some View {
        Section("Facts") {
            ForEach(card.facts, id: \.self) { fact in
                Text(fact)
            }
            .onDelete { offsets in card.facts.remove(atOffsets: offsets) }
            HStack {
                TextField("Add fact", text: $newFact)
                    .autocorrectionDisabled()
                Button("Add") {
                    let t = newFact.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    card.facts.append(t)
                    newFact = ""
                }
                .disabled(newFact.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var loopsSection: some View {
        Section("Open Loops") {
            ForEach(card.openLoops) { loop in
                VStack(alignment: .leading, spacing: 2) {
                    Text(loop.text)
                    Text("since \(loop.addedDate.formatted(.dateTime.month().day()))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .onDelete { offsets in card.openLoops.remove(atOffsets: offsets) }
            HStack {
                TextField("Add open loop", text: $newLoop)
                    .autocorrectionDisabled()
                Button("Add") {
                    let t = newLoop.trimmingCharacters(in: .whitespaces)
                    guard !t.isEmpty else { return }
                    card.openLoops.append(OpenLoop(text: t))
                    newLoop = ""
                }
                .disabled(newLoop.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var topicsSection: some View {
        Section("Topics") {
            ForEach(card.topics, id: \.self) { topic in
                HStack {
                    Text(topic)
                    Spacer()
                    Button(role: .destructive) {
                        card.topics.removeAll { $0 == topic }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                TextField("Add topic", text: $newTopic)
                    .autocorrectionDisabled()
                Button("Add") {
                    let t = newTopic.trimmingCharacters(in: .whitespaces).lowercased()
                    guard !t.isEmpty, !card.topics.contains(t) else { return }
                    card.topics.append(t)
                    newTopic = ""
                }
                .disabled(newTopic.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var notesSection: some View {
        Section("Notes") {
            TextEditor(text: $card.notes)
                .frame(minHeight: 80)
        }
    }

    private var footerSection: some View {
        Section {
            Text("Last triaged \(card.lastTriaged.formatted(.relative(presentation: .named)))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Delete thread card", role: .destructive) {
                confirmDelete = true
            }
        }
    }

    private func deleteCard() {
        context.delete(card)
        try? context.save()
        let all = (try? context.fetch(FetchDescriptor<ThreadContextCard>())) ?? []
        ProfileService().mirrorThreadCardsToAppGroup(all)
        dismiss()
    }
}
