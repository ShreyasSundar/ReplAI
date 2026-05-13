import Foundation

struct SharedProfileLoader: Sendable {
    private let defaults: UserDefaults?

    nonisolated init(suiteName: String = "group.com.PersonalAI.ReplAI") {
        defaults = UserDefaults(suiteName: suiteName)
    }

    nonisolated func loadProfile() -> UserProfileDTO {
        guard let data = defaults?.data(forKey: "user_profile"),
              let profile = try? JSONDecoder().decode(UserProfileDTO.self, from: data) else {
            return .default
        }
        return profile
    }

    nonisolated func loadContacts() -> [ContactDTO] {
        guard let data = defaults?.data(forKey: "contacts"),
              let contacts = try? JSONDecoder().decode([ContactDTO].self, from: data) else {
            return []
        }
        return contacts
    }

    /// Matches the first line of OCR text against known contact names.
    /// Uses exact match or prefix match (e.g. "Alice Johnson" matches contact "Alice").
    nonisolated func detectContact(from ocrText: String) -> ContactDTO? {
        let firstLine = ocrText.components(separatedBy: "\n")
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""
        guard !firstLine.isEmpty else { return nil }
        return loadContacts().first { contact in
            let line = firstLine.lowercased()
            let name = contact.name.lowercased()
            return line == name || line.hasPrefix(name + " ")
        }
    }

    nonisolated func loadTopics(for contactName: String) -> [String] {
        guard let data = defaults?.data(forKey: "contact_topics"),
              let all = try? JSONDecoder().decode([ContactTopicsDTO].self, from: data) else { return [] }
        return all.first { $0.contactName.lowercased() == contactName.lowercased() }?.topics ?? []
    }

    nonisolated func loadThreadCard(threadID: String, kind: ThreadKind) -> ThreadContextCardDTO? {
        guard let data = defaults?.data(forKey: "thread_context_cards"),
              let all = try? JSONDecoder().decode([ThreadContextCardDTO].self, from: data) else {
            return nil
        }
        return all.first { $0.threadID == threadID && $0.threadKind == kind }
    }
}
