import Foundation

struct UserProfileDTO: Codable {
    var name: String
    var defaultTone: ToneStyle
    var casualSignOff: String
    var formalSignOff: String
    var neverCommitTo: [String]
    var additionalContext: String
    var isOnboarded: Bool

    static var `default`: UserProfileDTO {
        UserProfileDTO(
            name: "",
            defaultTone: .casual,
            casualSignOff: "",
            formalSignOff: "",
            neverCommitTo: [],
            additionalContext: "",
            isOnboarded: false
        )
    }
}

extension UserProfileDTO {
    init(from model: UserProfile) {
        self.name = model.name
        self.defaultTone = model.defaultTone
        self.casualSignOff = model.casualSignOff
        self.formalSignOff = model.formalSignOff
        self.neverCommitTo = model.neverCommitTo
        self.additionalContext = model.additionalContext
        self.isOnboarded = model.isOnboarded
    }
}
