import Foundation
import SwiftData

@Model
class Contact: Codable {
    var name: String
    var relationship: String
    var preferredTone: ToneStyle
    var notes: String

    init(name: String, relationship: String, preferredTone: ToneStyle = .casual, notes: String = "") {
        self.name = name
        self.relationship = relationship
        self.preferredTone = preferredTone
        self.notes = notes
    }

    enum CodingKeys: String, CodingKey {
        case name, relationship, preferredTone, notes
    }

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        relationship = try c.decode(String.self, forKey: .relationship)
        preferredTone = try c.decode(ToneStyle.self, forKey: .preferredTone)
        notes = try c.decode(String.self, forKey: .notes)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(relationship, forKey: .relationship)
        try c.encode(preferredTone, forKey: .preferredTone)
        try c.encode(notes, forKey: .notes)
    }
}
