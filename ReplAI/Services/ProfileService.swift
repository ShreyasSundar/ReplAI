import Foundation
import SwiftData

struct ProfileService {
    private let appGroup = "group.com.PersonalAI.ReplAI"
    private var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    func saveProfile(_ profile: UserProfile, context: ModelContext) throws {
        context.insert(profile)
        try context.save()
        mirrorProfileToAppGroup(profile)
    }

    func mirrorProfileToAppGroup(_ profile: UserProfile) {
        guard let data = try? JSONEncoder().encode(UserProfileDTO(from: profile)) else { return }
        defaults?.set(data, forKey: "user_profile")
    }

    func mirrorContactsToAppGroup(_ contacts: [Contact]) {
        let dtos = contacts.map { ContactDTO(from: $0) }
        guard let data = try? JSONEncoder().encode(dtos) else { return }
        defaults?.set(data, forKey: "contacts")
    }

    func mirrorTopicsToAppGroup(_ topics: [ContactTopics]) {
        let dtos = topics.map { ContactTopicsDTO(contactName: $0.contactName, topics: $0.topics) }
        guard let data = try? JSONEncoder().encode(dtos) else { return }
        defaults?.set(data, forKey: "contact_topics")
    }

    func mirrorThreadCardsToAppGroup(_ cards: [ThreadContextCard]) {
        let dtos = cards.map { card in
            ThreadContextCardDTO(
                threadID: card.threadID,
                threadKind: card.threadKind,
                displayTitle: card.displayTitle,
                participants: card.participants,
                facts: card.facts,
                openLoops: card.openLoops,
                topics: card.topics,
                notes: card.notes,
                lastTriaged: card.lastTriaged,
                createdAt: card.createdAt
            )
        }
        guard let data = try? JSONEncoder().encode(dtos) else { return }
        UserDefaults(suiteName: appGroup)?.set(data, forKey: "thread_context_cards")
    }
}
