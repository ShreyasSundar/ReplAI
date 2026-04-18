import Foundation

struct TriageResult: Codable {
    let summary: String
    let urgency: UrgencyLevel
    let drafts: [DraftReply]
}

struct DraftReply: Identifiable, Codable {
    let id: UUID
    let style: String
    let text: String

    init(style: String, text: String) {
        self.id = UUID()
        self.style = style
        self.text = text
    }

    enum CodingKeys: String, CodingKey {
        case style, text
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.style = try container.decode(String.self, forKey: .style)
        self.text = try container.decode(String.self, forKey: .text)
    }
}

enum UrgencyLevel: String, Codable, Equatable {
    case high, medium, low
}
