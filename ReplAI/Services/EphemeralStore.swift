import Foundation

struct EphemeralTriageResult: Codable {
    let result: TriageResult
    let timestamp: Date

    var isExpired: Bool {
        Date().timeIntervalSince(timestamp) > 86400
    }
}

struct EphemeralStore {
    private let defaults: UserDefaults?
    private let key = "latest_triage_result"

    init(suiteName: String = "group.com.PersonalAI.ReplAI") {
        defaults = UserDefaults(suiteName: suiteName)
    }

    func save(_ result: TriageResult) {
        let entry = EphemeralTriageResult(result: result, timestamp: Date())
        defaults?.set(try? JSONEncoder().encode(entry), forKey: key)
    }

    func load() -> EphemeralTriageResult? {
        guard let data = defaults?.data(forKey: key),
              let entry = try? JSONDecoder().decode(EphemeralTriageResult.self, from: data) else { return nil }
        if entry.isExpired {
            clear()
            return nil
        }
        return entry
    }

    func clear() {
        defaults?.removeObject(forKey: key)
    }
}
