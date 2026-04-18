import Foundation
import SwiftData

@Model
class Contact {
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
