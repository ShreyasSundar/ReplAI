import XCTest
@testable import ReplAI

final class UserProfileTests: XCTestCase {
    func testUserProfileCodableRoundTrip() throws {
        let profile = UserProfile(
            name: "Shreyas",
            defaultTone: .casual,
            casualSignOff: "S",
            formalSignOff: "Shreyas",
            neverCommitTo: ["meetings without checking calendar"],
            additionalContext: "Works in tech",
            isOnboarded: true
        )

        let data = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(UserProfile.self, from: data)

        XCTAssertEqual(decoded.name, profile.name)
        XCTAssertEqual(decoded.defaultTone, profile.defaultTone)
        XCTAssertEqual(decoded.casualSignOff, profile.casualSignOff)
        XCTAssertEqual(decoded.formalSignOff, profile.formalSignOff)
        XCTAssertEqual(decoded.neverCommitTo, profile.neverCommitTo)
        XCTAssertEqual(decoded.additionalContext, profile.additionalContext)
        XCTAssertEqual(decoded.isOnboarded, profile.isOnboarded)
    }

    func testContactCodableRoundTrip() throws {
        let contact = Contact(
            name: "Alice",
            relationship: "manager",
            preferredTone: .professional,
            notes: "Working on Q2 planning"
        )

        let data = try JSONEncoder().encode(contact)
        let decoded = try JSONDecoder().decode(Contact.self, from: data)

        XCTAssertEqual(decoded.name, contact.name)
        XCTAssertEqual(decoded.relationship, contact.relationship)
        XCTAssertEqual(decoded.preferredTone, contact.preferredTone)
        XCTAssertEqual(decoded.notes, contact.notes)
    }

    func testUserProfileDefault() {
        let profile = UserProfile.default
        XCTAssertFalse(profile.isOnboarded)
        XCTAssertEqual(profile.defaultTone, .casual)
    }

    func testTriageResultStructure() {
        let result = TriageResult(
            summary: "Test summary",
            urgency: .high,
            drafts: [DraftReply(style: "casual", text: "Hey!")]
        )
        XCTAssertEqual(result.drafts.count, 1)
        XCTAssertEqual(result.urgency, .high)
    }
}
