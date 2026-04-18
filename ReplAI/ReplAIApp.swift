import SwiftUI
import SwiftData

@main
struct ReplAIApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    // replai:// URL scheme entry point — reserved for future direct-launch flows
                    guard url.scheme == "replai" else { return }
                }
        }
        .modelContainer(for: [UserProfile.self, Contact.self])
    }
}
