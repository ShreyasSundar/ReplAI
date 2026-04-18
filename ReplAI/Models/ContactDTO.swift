import Foundation

struct ContactDTO: Codable {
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
}

extension ContactDTO {
    init(from model: Contact) {
        self.name = model.name
        self.relationship = model.relationship
        self.preferredTone = model.preferredTone
        self.notes = model.notes
    }
}
