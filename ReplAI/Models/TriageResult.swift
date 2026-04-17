import Foundation

struct TriageResult {
    let summary: String
    let urgency: UrgencyLevel
    let drafts: [DraftReply]
}

struct DraftReply: Identifiable {
    let id = UUID()
    let style: String
    let text: String
}

enum UrgencyLevel: String, Codable, Equatable {
    case high, medium, low
}
