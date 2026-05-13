import Foundation
import SwiftData

@Model
class ThreadContextCard {
    var threadID: String
    var threadKindRaw: String
    var displayTitle: String
    var participants: [String]
    var facts: [String]
    var openLoops: [OpenLoop]
    var topics: [String]
    var notes: String
    var lastTriaged: Date
    var createdAt: Date

    var threadKind: ThreadKind {
        get { ThreadKind(rawValue: threadKindRaw) ?? .oneOnOne }
        set { threadKindRaw = newValue.rawValue }
    }

    init(
        threadID: String,
        threadKind: ThreadKind,
        displayTitle: String,
        participants: [String] = [],
        facts: [String] = [],
        openLoops: [OpenLoop] = [],
        topics: [String] = [],
        notes: String = "",
        lastTriaged: Date = Date(),
        createdAt: Date = Date()
    ) {
        self.threadID = threadID
        self.threadKindRaw = threadKind.rawValue
        self.displayTitle = displayTitle
        self.participants = participants
        self.facts = facts
        self.openLoops = openLoops
        self.topics = topics
        self.notes = notes
        self.lastTriaged = lastTriaged
        self.createdAt = createdAt
    }
}
