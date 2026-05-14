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
        .onReceive(NotificationCenter.default.publisher(for: .applyPendingThreadCard)) { _ in
            applyPendingThreadCardUpdate()
        }
    }

    private func applyPendingThreadCardUpdate() {
        let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")
        guard let data = defaults?.data(forKey: "pending_thread_card_update"),
              let update = try? JSONDecoder().decode(PendingThreadCardUpdate.self, from: data) else { return }

        let tid = update.threadID
        let kindRaw = update.threadKind.rawValue
        let descriptor = FetchDescriptor<ThreadContextCard>(
            predicate: #Predicate { $0.threadID == tid && $0.threadKindRaw == kindRaw }
        )
        let card: ThreadContextCard
        if let existing = try? context.fetch(descriptor).first {
            card = existing
            // Refresh displayTitle/participants on every apply so renames propagate.
            card.displayTitle = update.displayTitle
            card.participants = update.participants
        } else {
            card = ThreadContextCard(
                threadID: update.threadID,
                threadKind: update.threadKind,
                displayTitle: update.displayTitle,
                participants: update.participants
            )
            context.insert(card)
        }

        ContextCardUpdater.apply(
            update: update.contextUpdate ?? ContextUpdate(),
            topicsToMerge: update.topicsToMerge,
            to: card
        )

        do {
            try context.save()
            // Only consume the pending key after the apply has been durably persisted —
            // a crash mid-apply with the key already removed would lose the delta.
            defaults?.removeObject(forKey: "pending_thread_card_update")
            let all = (try? context.fetch(FetchDescriptor<ThreadContextCard>())) ?? []
            ProfileService().mirrorThreadCardsToAppGroup(all)
        } catch {
            // Leave the pending key in place so the next scenePhase active retries.
        }
    }

    private var mainTabView: some View {
        TabView {
            LatestTriageView()
                .tabItem { Label("Latest", systemImage: "bubble.left.and.text.bubble.right") }

            ThreadsListView()
                .tabItem { Label("Threads", systemImage: "person.2.wave.2") }

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("Settings", systemImage: "gear") }
        }
    }
}
