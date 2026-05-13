import Foundation
import SwiftData

@Model
class ContactTopics {
    var contactName: String
    var topics: [String]
    var lastUpdated: Date

    init(contactName: String, topics: [String] = []) {
        self.contactName = contactName
        self.topics = topics
        self.lastUpdated = Date()
    }
}
