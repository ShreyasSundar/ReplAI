import SwiftUI

struct SettingsView: View {
    @State private var apiKey = ""
    @State private var savedConfirmation = false
    private let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")

    var body: some View {
        Form {
            Section {
                SecureField("sk-ant-...", text: $apiKey)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button(savedConfirmation ? "Saved ✓" : "Save Key") {
                    defaults?.set(apiKey, forKey: "claude_api_key")
                    savedConfirmation = true
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        savedConfirmation = false
                    }
                }
                .disabled(apiKey.isEmpty)
                .foregroundStyle(savedConfirmation ? .green : .accentColor)
            } header: {
                Text("Anthropic API Key")
            } footer: {
                Text("Get your key at console.anthropic.com. Stored in the App Group shared container.")
            }
        }
        .navigationTitle("Settings")
        .onAppear {
            apiKey = defaults?.string(forKey: "claude_api_key") ?? ""
        }
    }
}
