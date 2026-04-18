import Foundation
import SwiftData

enum ToneStyle: String, CaseIterable, Codable, Equatable {
    case casual = "Casual"
    case professional = "Professional"
    case brief = "Brief"
}

@Model
class UserProfile {
    var name: String
    var defaultTone: ToneStyle
    var casualSignOff: String
    var formalSignOff: String
    var neverCommitTo: [String]
    var additionalContext: String
    var isOnboarded: Bool

    init(
        name: String = "",
        defaultTone: ToneStyle = .casual,
        casualSignOff: String = "",
        formalSignOff: String = "",
        neverCommitTo: [String] = [],
        additionalContext: String = "",
        isOnboarded: Bool = false
    ) {
        self.name = name
        self.defaultTone = defaultTone
        self.casualSignOff = casualSignOff
        self.formalSignOff = formalSignOff
        self.neverCommitTo = neverCommitTo
        self.additionalContext = additionalContext
        self.isOnboarded = isOnboarded
    }
}
