import Foundation

enum ThreadKind: String, Codable, Sendable {
    case oneOnOne, group
}

struct OpenLoop: Codable, Sendable, Identifiable, Equatable {
    let id: UUID
    var text: String
    var addedDate: Date

    init(id: UUID = UUID(), text: String, addedDate: Date = Date()) {
        self.id = id
        self.text = text
        self.addedDate = addedDate
    }
}

struct ThreadContextCardDTO: Codable, Sendable {
    var threadID: String
    var threadKind: ThreadKind
    var displayTitle: String
    var participants: [String]
    var facts: [String]
    var openLoops: [OpenLoop]
    var topics: [String]
    var notes: String
    var lastTriaged: Date
    var createdAt: Date
}

struct PendingThreadCardUpdate: Codable, Sendable {
    var threadID: String
    var threadKind: ThreadKind
    var displayTitle: String
    var participants: [String]
    var topicsToMerge: [String]
    var contextUpdate: ContextUpdate?
}
