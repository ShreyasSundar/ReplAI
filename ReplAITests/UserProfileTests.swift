import XCTest
@testable import ReplAI

final class UserProfileTests: XCTestCase {
    func testUserProfileDTOCodableRoundTrip() throws {
        let dto = UserProfileDTO(
            name: "Shreyas",
            defaultTone: .casual,
            casualSignOff: "S",
            formalSignOff: "Shreyas",
            neverCommitTo: ["meetings without checking calendar"],
            additionalContext: "Works in tech",
            isOnboarded: true
        )
        let data = try JSONEncoder().encode(dto)
        let decoded = try JSONDecoder().decode(UserProfileDTO.self, from: data)
        XCTAssertEqual(decoded.name, dto.name)
        XCTAssertEqual(decoded.defaultTone, dto.defaultTone)
        XCTAssertEqual(decoded.casualSignOff, dto.casualSignOff)
        XCTAssertEqual(decoded.formalSignOff, dto.formalSignOff)
        XCTAssertEqual(decoded.neverCommitTo, dto.neverCommitTo)
        XCTAssertEqual(decoded.additionalContext, dto.additionalContext)
        XCTAssertEqual(decoded.isOnboarded, dto.isOnboarded)
    }

    func testContactDTOCodableRoundTrip() throws {
        let dto = ContactDTO(
            name: "Alice",
            relationship: "manager",
            preferredTone: .professional,
            notes: "Working on Q2 planning"
        )
        let data = try JSONEncoder().encode(dto)
        let decoded = try JSONDecoder().decode(ContactDTO.self, from: data)
        XCTAssertEqual(decoded.name, dto.name)
        XCTAssertEqual(decoded.relationship, dto.relationship)
        XCTAssertEqual(decoded.preferredTone, dto.preferredTone)
        XCTAssertEqual(decoded.notes, dto.notes)
    }

    func testUserProfileDTODefault() {
        let dto = UserProfileDTO.default
        XCTAssertFalse(dto.isOnboarded)
        XCTAssertEqual(dto.defaultTone, .casual)
    }

    func testTriageResultStructure() {
        let result = TriageResult(
            summary: "Test summary",
            urgency: .high,
            drafts: [DraftReply(style: "casual", text: "Hey!")]
        )
        XCTAssertEqual(result.summary, "Test summary")
        XCTAssertEqual(result.urgency, .high)
        XCTAssertEqual(result.drafts.count, 1)
        XCTAssertEqual(result.drafts[0].style, "casual")
        XCTAssertEqual(result.drafts[0].text, "Hey!")
    }

    func testUserProfileDTOFromModel() {
        let model = UserProfile(
            name: "Shreyas",
            defaultTone: .professional,
            casualSignOff: "S",
            formalSignOff: "Shreyas",
            neverCommitTo: ["calls"],
            additionalContext: "Tech",
            isOnboarded: true
        )
        let dto = UserProfileDTO(from: model)
        XCTAssertEqual(dto.name, model.name)
        XCTAssertEqual(dto.defaultTone, model.defaultTone)
        XCTAssertEqual(dto.isOnboarded, model.isOnboarded)
    }

    func testContactDTOFromModel() {
        let model = Contact(name: "Bob", relationship: "colleague", preferredTone: .brief, notes: "Remote")
        let dto = ContactDTO(from: model)
        XCTAssertEqual(dto.name, model.name)
        XCTAssertEqual(dto.relationship, model.relationship)
        XCTAssertEqual(dto.preferredTone, model.preferredTone)
    }
}
