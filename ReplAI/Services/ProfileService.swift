import Foundation
import SwiftData

struct ProfileService {
    private let appGroup = "group.com.PersonalAI.ReplAI"
    private var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    func saveProfile(_ profile: UserProfile, context: ModelContext) {
        context.insert(profile)
        try? context.save()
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
}
