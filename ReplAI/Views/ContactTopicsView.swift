import SwiftUI
import SwiftData

struct ContactTopicsView: View {
    let contactName: String
    @Query private var allTopics: [ContactTopics]
    @Environment(\.modelContext) private var context
    @State private var newTopic = ""

    private var entry: ContactTopics? {
        allTopics.first { $0.contactName == contactName }
    }

    var body: some View {
        List {
            Section {
                ForEach(entry?.topics ?? [], id: \.self) { topic in
                    Text(topic)
                }
                .onDelete { offsets in
                    guard let e = entry else { return }
                    e.topics.remove(atOffsets: offsets)
                    e.lastUpdated = Date()
                }
            } header: {
                Text("Topics ReplAI has learned")
            } footer: {
                Text("Used to give Claude context about your conversations with \(contactName).")
                    .font(.caption)
            }

            Section("Add topic") {
                HStack {
                    TextField("e.g. project deadline", text: $newTopic)
                        .autocorrectionDisabled()
                    Button("Add") {
                        let trimmed = newTopic.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty else { return }
                        if let e = entry {
                            e.topics.append(trimmed)
                            e.lastUpdated = Date()
                        } else {
                            context.insert(ContactTopics(contactName: contactName, topics: [trimmed]))
                        }
                        newTopic = ""
                    }
                    .disabled(newTopic.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .navigationTitle("\(contactName) — Topics")
    }
}
