import SwiftUI

struct SettingsView: View {
    @State private var apiKey = ""
    @State private var braveApiKey = ""
    @State private var savedAPIKey = false
    @State private var savedBraveKey = false
    @State private var isGoogleSignedIn = false
    private let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")

    var body: some View {
        Form {
            Section("People") {
                NavigationLink {
                    ContactsView()
                } label: {
                    Label("Contacts", systemImage: "person.crop.circle")
                }
            }

            Section {
                SecureField("sk-ant-...", text: $apiKey)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button(savedAPIKey ? "Saved ✓" : "Save Key") {
                    defaults?.set(apiKey, forKey: "claude_api_key")
                    savedAPIKey = true
                    Task { try? await Task.sleep(for: .seconds(2)); savedAPIKey = false }
                }
                .disabled(apiKey.isEmpty)
                .foregroundStyle(savedAPIKey ? .green : .accentColor)
            } header: {
                Text("Anthropic API Key")
            } footer: {
                Text("Get your key at console.anthropic.com.")
            }

            Section {
                SecureField("BSA...", text: $braveApiKey)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button(savedBraveKey ? "Saved ✓" : "Save Key") {
                    defaults?.set(braveApiKey, forKey: "brave_api_key")
                    savedBraveKey = true
                    Task { try? await Task.sleep(for: .seconds(2)); savedBraveKey = false }
                }
                .disabled(braveApiKey.isEmpty)
                .foregroundStyle(savedBraveKey ? .green : .accentColor)
            } header: {
                Text("Brave Search API Key")
            } footer: {
                Text("Used when Claude needs to look something up. Get key at api.search.brave.com.")
            }

            Section {
                if isGoogleSignedIn {
                    Label("Connected", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Button("Sign Out", role: .destructive) {
                        GoogleAuthService.shared.signOut()
                        isGoogleSignedIn = false
                    }
                } else {
                    Button("Sign in with Google") {
                        Task {
                            try? await GoogleAuthService.shared.signIn()
                            isGoogleSignedIn = GoogleAuthService.shared.isSignedIn
                        }
                    }
                }
            } header: {
                Text("Google Account")
            } footer: {
                Text("Required for Calendar availability checks and Gmail inbox search.")
            }

            Section("ReplAI Keyboard") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Reply directly from any app")
                        .font(.subheadline.weight(.semibold))
                    Text("Set ReplAI as your keyboard to see draft suggestions above the keys — tap one to insert instantly, no clipboard needed.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)

                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("Open Keyboard Settings", systemImage: "keyboard")
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Setup steps:")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ForEach([
                        "Settings → General → Keyboard → Keyboards",
                        "Tap Add New Keyboard → ReplAI",
                        "Tap ReplAI → Allow Full Access → Allow"
                    ], id: \.self) { step in
                        Text("• " + step)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .navigationTitle("Settings")
        .onAppear {
            apiKey = defaults?.string(forKey: "claude_api_key") ?? ""
            braveApiKey = defaults?.string(forKey: "brave_api_key") ?? ""
            isGoogleSignedIn = GoogleAuthService.shared.isSignedIn
        }
    }
}
