import Foundation
import SwiftData

enum ToneStyle: String, CaseIterable, Codable, Equatable {
    case casual = "Casual"
    case professional = "Professional"
    case brief = "Brief"
}

@Model
class UserProfile: Codable {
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

    enum CodingKeys: String, CodingKey {
        case name, defaultTone, casualSignOff, formalSignOff
        case neverCommitTo, additionalContext, isOnboarded
    }

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        defaultTone = try c.decode(ToneStyle.self, forKey: .defaultTone)
        casualSignOff = try c.decode(String.self, forKey: .casualSignOff)
        formalSignOff = try c.decode(String.self, forKey: .formalSignOff)
        neverCommitTo = try c.decode([String].self, forKey: .neverCommitTo)
        additionalContext = try c.decode(String.self, forKey: .additionalContext)
        isOnboarded = try c.decode(Bool.self, forKey: .isOnboarded)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(defaultTone, forKey: .defaultTone)
        try c.encode(casualSignOff, forKey: .casualSignOff)
        try c.encode(formalSignOff, forKey: .formalSignOff)
        try c.encode(neverCommitTo, forKey: .neverCommitTo)
        try c.encode(additionalContext, forKey: .additionalContext)
        try c.encode(isOnboarded, forKey: .isOnboarded)
    }

    static var `default`: UserProfile {
        UserProfile(name: "", defaultTone: .casual, isOnboarded: false)
    }
}
