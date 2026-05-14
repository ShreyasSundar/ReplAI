import SwiftUI
import SwiftData

@main
struct ReplAIApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    guard url.scheme == "replai" else { return }
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    NotificationCenter.default.post(name: .applyPendingTopics, object: nil)
                    NotificationCenter.default.post(name: .applyPendingThreadCard, object: nil)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                    flushPendingDraftCopy()
                }
                .task(id: "migrate-thread-cards") {
                    await MainActor.run {
                        if let container = try? ModelContainer(for: UserProfile.self, Contact.self, ContactTopics.self, ThreadContextCard.self) {
                            ContextCardMigrator().migrate(context: container.mainContext)
                        }
                    }
                }
        }
        .modelContainer(for: [UserProfile.self, Contact.self, ContactTopics.self, ThreadContextCard.self])
    }
}

extension Notification.Name {
    static let applyPendingTopics = Notification.Name("replai.applyPendingTopics")
    static let applyPendingThreadCard = Notification.Name("replai.applyPendingThreadCard")
}

private func flushPendingDraftCopy() {
    let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")
    defaults?.synchronize()
    guard let draft = defaults?.string(forKey: "pending_draft_copy"), !draft.isEmpty else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
        UIPasteboard.general.string = draft
        if UIPasteboard.general.string == draft {
            defaults?.removeObject(forKey: "pending_draft_copy")
            defaults?.synchronize()
        }
    }
}
