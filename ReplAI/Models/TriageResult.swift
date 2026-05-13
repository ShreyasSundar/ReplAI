import Foundation

struct TriageResult: Codable, Sendable {
    let summary: String
    let urgency: UrgencyLevel
    let topics: [String]
    let drafts: [DraftReply]

    init(summary: String, urgency: UrgencyLevel, topics: [String] = [], drafts: [DraftReply]) {
        self.summary = summary
        self.urgency = urgency
        self.topics = topics
        self.drafts = drafts
    }
}

struct DraftReply: Identifiable, Codable, Sendable {
    let id: UUID
    let style: String
    let text: String

    init(style: String, text: String) {
        self.id = UUID()
        self.style = style
        self.text = text
    }

    enum CodingKeys: String, CodingKey { case style, text }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.style = try container.decode(String.self, forKey: .style)
        self.text = try container.decode(String.self, forKey: .text)
    }
}

enum UrgencyLevel: String, Codable, Equatable, Sendable {
    case high, medium, low
}
