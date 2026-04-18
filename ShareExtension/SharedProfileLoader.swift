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

    /// Matches the first line of OCR text against known contact names (case-insensitive).
    func detectContact(from ocrText: String) -> ContactDTO? {
        let firstLine = ocrText.components(separatedBy: "\n").first ?? ""
        return loadContacts().first {
            firstLine.localizedCaseInsensitiveContains($0.name)
        }
    }
}
