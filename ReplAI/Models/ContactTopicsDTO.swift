import Foundation

struct ContactTopicsDTO: Codable, Sendable {
    var contactName: String
    var topics: [String]
}
