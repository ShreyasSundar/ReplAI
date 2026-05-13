import SwiftUI
import SwiftData

struct ContactsView: View {
    @Environment(\.modelContext) private var context
    @Query private var contacts: [Contact]
    @State private var showAddContact = false

    var body: some View {
        List {
            ForEach(contacts) { contact in
                NavigationLink(destination: EditContactView(contact: contact)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.name).font(.body)
                        Text(contact.relationship)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onDelete(perform: deleteContact)
        }
        .overlay {
            if contacts.isEmpty {
                ContentUnavailableView(
                    "No Contacts",
                    systemImage: "person.crop.circle.badge.plus",
                    description: Text("Add contacts to get personalized reply drafts.")
                )
            }
        }
        .navigationTitle("Contacts")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showAddContact = true } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddContact) {
            AddContactView { newContact in
                context.insert(newContact)
                try? context.save()
            }
        }
        .onChange(of: contacts) { _, newContacts in
            ProfileService().mirrorContactsToAppGroup(newContacts)
        }
    }

    private func deleteContact(at offsets: IndexSet) {
        for index in offsets {
            let contact = contacts[index]
            context.delete(contact)
        }
        // Mirror remaining contacts (filter deleted indices out)
        let remaining = contacts.enumerated().filter { !offsets.contains($0.offset) }.map { $0.element }
        ProfileService().mirrorContactsToAppGroup(remaining)
    }
}

struct AddContactView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var relationship = ""
    @State private var tone = ToneStyle.casual
    @State private var notes = ""

    let onSave: (Contact) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name (as shown in thread header)", text: $name)
                TextField("Relationship (e.g. manager, close friend)", text: $relationship)
                Picker("Preferred tone", selection: $tone) {
                    ForEach(ToneStyle.allCases, id: \.self) {
                        Text($0.rawValue).tag($0)
                    }
                }
                TextField("Notes (e.g. Currently on parental leave)",
                          text: $notes, axis: .vertical)
                    .lineLimit(2, reservesSpace: true)
            }
            .navigationTitle("New Contact")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(Contact(name: name, relationship: relationship,
                                       preferredTone: tone, notes: notes))
                        dismiss()
                    }
                    .disabled(name.isEmpty || relationship.isEmpty)
                }
            }
        }
    }
}

struct EditContactView: View {
    @Environment(\.modelContext) private var context
    @Query private var allContacts: [Contact]
    @Query private var allTopics: [ContactTopics]
    @Bindable var contact: Contact

    private var topicCount: Int {
        allTopics.first { $0.contactName == contact.name }?.topics.count ?? 0
    }

    var body: some View {
        Form {
            TextField("Name", text: $contact.name)
            TextField("Relationship", text: $contact.relationship)
            Picker("Preferred tone", selection: $contact.preferredTone) {
                ForEach(ToneStyle.allCases, id: \.self) {
                    Text($0.rawValue).tag($0)
                }
            }
            TextField("Notes", text: $contact.notes, axis: .vertical)
                .lineLimit(2, reservesSpace: true)

            Section {
                NavigationLink("Topics (\(topicCount) learned)") {
                    ContactTopicsView(contactName: contact.name)
                }
            }
        }
        .navigationTitle(contact.name)
        .onChange(of: contact.name) { _, _ in syncContacts() }
        .onChange(of: contact.relationship) { _, _ in syncContacts() }
        .onChange(of: contact.notes) { _, _ in syncContacts() }
        .onChange(of: contact.preferredTone) { _, _ in syncContacts() }
    }

    private func syncContacts() {
        try? context.save()
        ProfileService().mirrorContactsToAppGroup(allContacts)
    }
}
