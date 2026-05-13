import Foundation
import SwiftData
import os

struct ContextCardMigrator {
    private let log = Logger(subsystem: "com.PersonalAI.ReplAI", category: "migrate")
    private let defaults: UserDefaults
    private let guardKey: String

    init(defaults: UserDefaults = .standard, guardKey: String = "migrated_to_thread_cards_v1") {
        self.defaults = defaults
        self.guardKey = guardKey
    }

    @MainActor
    func migrate(context: ModelContext) {
        if defaults.bool(forKey: guardKey) {
            log.debug("migration guard set, skipping")
            return
        }
        do {
            let existing = try context.fetch(FetchDescriptor<ContactTopics>())
            let cards = try context.fetch(FetchDescriptor<ThreadContextCard>())
            let existingKeys = Set(cards.map { "\($0.threadID)|\($0.threadKindRaw)" })

            for topics in existing {
                let key = "\(topics.contactName)|\(ThreadKind.oneOnOne.rawValue)"
                if !existingKeys.contains(key) {
                    let card = ThreadContextCard(
                        threadID: topics.contactName,
                        threadKind: .oneOnOne,
                        displayTitle: topics.contactName,
                        participants: [topics.contactName],
                        topics: topics.topics,
                        lastTriaged: topics.lastUpdated,
                        createdAt: topics.lastUpdated
                    )
                    context.insert(card)
                }
                context.delete(topics)
            }
            try context.save()
            defaults.set(true, forKey: guardKey)
            log.info("migration complete: \(existing.count, privacy: .public) rows processed")
        } catch {
            log.error("migration failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
