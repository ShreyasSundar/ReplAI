import Foundation

struct TriageResult: Codable, Sendable {
    let summary: String
    let urgency: UrgencyLevel
    let topics: [String]
    let drafts: [DraftReply]
    let contextUpdate: ContextUpdate?

    init(
        summary: String,
        urgency: UrgencyLevel,
        topics: [String] = [],
        drafts: [DraftReply],
        contextUpdate: ContextUpdate? = nil
    ) {
        self.summary = summary
        self.urgency = urgency
        self.topics = topics
        self.drafts = drafts
        self.contextUpdate = contextUpdate
    }

    enum CodingKeys: String, CodingKey {
        case summary, urgency, topics, drafts
        case contextUpdate = "context_update"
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

struct ContextUpdate: Codable, Sendable, Equatable {
    var factsToAdd: [String]
    var factsToRemove: [String]
    var openLoopsToAdd: [LoopAddRequest]
    var openLoopsToClose: [String]
    var notesAppend: String

    init(
        factsToAdd: [String] = [],
        factsToRemove: [String] = [],
        openLoopsToAdd: [LoopAddRequest] = [],
        openLoopsToClose: [String] = [],
        notesAppend: String = ""
    ) {
        self.factsToAdd = factsToAdd
        self.factsToRemove = factsToRemove
        self.openLoopsToAdd = openLoopsToAdd
        self.openLoopsToClose = openLoopsToClose
        self.notesAppend = notesAppend
    }

    enum CodingKeys: String, CodingKey {
        case factsToAdd = "facts_to_add"
        case factsToRemove = "facts_to_remove"
        case openLoopsToAdd = "open_loops_to_add"
        case openLoopsToClose = "open_loops_to_close"
        case notesAppend = "notes_append"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.factsToAdd = (try? c.decode([String].self, forKey: .factsToAdd)) ?? []
        self.factsToRemove = (try? c.decode([String].self, forKey: .factsToRemove)) ?? []
        self.openLoopsToAdd = (try? c.decode([LoopAddRequest].self, forKey: .openLoopsToAdd)) ?? []
        self.openLoopsToClose = (try? c.decode([String].self, forKey: .openLoopsToClose)) ?? []
        self.notesAppend = (try? c.decode(String.self, forKey: .notesAppend)) ?? ""
    }
}

struct LoopAddRequest: Codable, Sendable, Equatable {
    var text: String
}
