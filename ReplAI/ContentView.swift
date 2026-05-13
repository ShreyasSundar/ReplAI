import SwiftUI
import SwiftData

struct ContentView: View {
    @Query private var profiles: [UserProfile]
    @State private var isOnboarded = false
    @Environment(\.modelContext) private var context

    var body: some View {
        Group {
            if isOnboarded {
                mainTabView
            } else {
                ProfileSetupView(onComplete: {
                    isOnboarded = true
                })
            }
        }
        .onAppear {
            isOnboarded = profiles.first?.isOnboarded == true
        }
        .onChange(of: profiles) { _, newProfiles in
            isOnboarded = newProfiles.first?.isOnboarded == true
        }
        .onReceive(NotificationCenter.default.publisher(for: .applyPendingTopics)) { _ in
            applyPendingTopicsUpdate()
        }
    }

    private func applyPendingTopicsUpdate() {
        let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")
        guard let data = defaults?.data(forKey: "pending_topics_update"),
              let update = try? JSONDecoder().decode(ContactTopicsDTO.self, from: data) else { return }
        defaults?.removeObject(forKey: "pending_topics_update")

        let name = update.contactName
        let descriptor = FetchDescriptor<ContactTopics>(predicate: #Predicate { $0.contactName == name })
        if let existing = try? context.fetch(descriptor).first {
            existing.topics = Array(Set(existing.topics + update.topics))
            existing.lastUpdated = Date()
        } else {
            context.insert(ContactTopics(contactName: update.contactName, topics: update.topics))
        }
        try? context.save()
    }

    private var mainTabView: some View {
        TabView {
            LatestTriageView()
                .tabItem { Label("Latest", systemImage: "bubble.left.and.text.bubble.right") }

            NavigationStack {
                ContactsView()
            }
            .tabItem { Label("Contacts", systemImage: "person.2") }

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}
