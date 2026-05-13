import SwiftUI
import SwiftData

struct ProfileSetupView: View {
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var tone = ToneStyle.casual
    @State private var casualSignOff = ""
    @State private var formalSignOff = ""
    @State private var neverCommit = ""
    @State private var additionalContext = ""
    @State private var showBackTapInstructions = false

    let onComplete: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("About You") {
                    TextField("Your name", text: $name)
                    Picker("Default tone", selection: $tone) {
                        ForEach(ToneStyle.allCases, id: \.self) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }
                }
                Section("Sign-offs") {
                    TextField("Casual (e.g. S)", text: $casualSignOff)
                    TextField("Formal (e.g. Shreyas)", text: $formalSignOff)
                }
                Section {
                    TextField("e.g. meetings without checking calendar", text: $neverCommit)
                } header: {
                    Text("Never commit to")
                } footer: {
                    Text("Comma-separated. Claude will avoid these in drafts.")
                }
                Section("Additional context") {
                    TextField("e.g. Works in tech, based in Seattle",
                              text: $additionalContext, axis: .vertical)
                        .lineLimit(3, reservesSpace: true)
                }
                Section {
                    Button("Set up Back Tap") { showBackTapInstructions = true }
                } header: {
                    Text("Quick Launch")
                } footer: {
                    Text("Assigns a Back Tap gesture to trigger ReplAI automatically.")
                }
            }
            .navigationTitle("Set Up Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .sheet(isPresented: $showBackTapInstructions) {
            BackTapInstructionsView()
        }
    }

    private func save() {
        let profile = UserProfile(
            name: name.trimmingCharacters(in: .whitespaces),
            defaultTone: tone,
            casualSignOff: casualSignOff,
            formalSignOff: formalSignOff,
            neverCommitTo: neverCommit
                .components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty },
            additionalContext: additionalContext,
            isOnboarded: true
        )
        try? ProfileService().saveProfile(profile, context: context)
        onComplete()
    }
}

struct BackTapInstructionsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("One-time setup") {
                    Label("Settings → Accessibility → Touch → Back Tap → Double Tap",
                          systemImage: "1.circle")
                    Label("Select: Shortcut → \"Triage Message\"",
                          systemImage: "2.circle")
                }
                Section("Create the Shortcut (if not done)") {
                    Label("Open Shortcuts app → tap +", systemImage: "3.circle")
                    Label("Add action: Take Screenshot", systemImage: "4.circle")
                    Label("Add action: Share → choose ReplAI", systemImage: "5.circle")
                    Label("Name it: \"Triage Message\"", systemImage: "6.circle")
                }
                Section {
                    Text("After setup, double-tap the back of your phone while viewing any message thread to triage it instantly.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Back Tap Setup")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
