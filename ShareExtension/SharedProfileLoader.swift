import Foundation

struct SharedProfileLoader {
    private let defaults: UserDefaults?

    init(suiteName: String = "group.com.PersonalAI.ReplAI") {
        defaults = UserDefaults(suiteName: suiteName)
    }

    func loadProfile() -> UserProfileDTO {
        guard let data = defaults?.data(forKey: "user_profile"),
              let profile = try? JSONDecoder().decode(UserProfileDTO.self, from: data) else {
            return .default
        }
        return profile
    }

    func loadContacts() -> [ContactDTO] {
        guard let data = defaults?.data(forKey: "contacts"),
              let contacts = try? JSONDecoder().decode([ContactDTO].self, from: data) else {
            return []
        }
        return contacts
    }

    /// Matches the first line of OCR text against known contact names.
    /// Uses exact match or prefix match (e.g. "Alice Johnson" matches contact "Alice").
    func detectContact(from ocrText: String) -> ContactDTO? {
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
}
