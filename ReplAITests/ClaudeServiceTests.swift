import XCTest
@testable import ReplAI

final class ClaudeServiceTests: XCTestCase {
    private var service: ClaudeService!

    override func setUp() {
        super.setUp()
        service = ClaudeService()
    }

    private func makeEndTurnJSON(_ triageText: String) -> Data {
        let escaped = triageText.replacingOccurrences(of: "\"", with: "\\\"")
        let json = """
        {"stop_reason":"end_turn","content":[{"type":"text","text":"\(escaped)"}]}
        """
        return json.data(using: .utf8)!
    }

    func testParseValidResponse() async throws {
        let triage = #"{"summary":"They want coffee tomorrow","urgency":"medium","topics":[],"drafts":[{"style":"casual","text":"Sure!"},{"style":"direct","text":"Yes, that works."},{"style":"witty","text":"Ok."}]}"#
        let parsed = try await service.parseAPIResponse(data: makeEndTurnJSON(triage))
        let result = try await service.parseTriageJSON(from: parsed.textContent ?? "")
        XCTAssertEqual(result.summary, "They want coffee tomorrow")
        XCTAssertEqual(result.urgency, .medium)
        XCTAssertEqual(result.drafts.count, 3)
        XCTAssertEqual(result.drafts[0].style, "casual")
    }

    func testParseResponseStripsMarkdownFences() async throws {
        let text = "```json\n{\"summary\":\"Test\",\"urgency\":\"low\",\"topics\":[],\"drafts\":[{\"style\":\"casual\",\"text\":\"Hi\"}]}\n```"
        let result = try await service.parseTriageJSON(from: text)
        XCTAssertEqual(result.summary, "Test")
        XCTAssertEqual(result.urgency, .low)
    }

    func testParseResponseThrowsOnMalformedJSON() async {
        do {
            _ = try await service.parseAPIResponse(data: "not json".data(using: .utf8)!)
            XCTFail("Expected an error to be thrown")
        } catch {
            // Any error is acceptable — malformed data cannot be parsed
        }
    }

    func testBuildSystemPromptContainsName() async {
        let profile = UserProfileDTO(name: "Shreyas", defaultTone: .casual,
                                     casualSignOff: "S", formalSignOff: "Shreyas",
                                     neverCommitTo: ["calls after 6pm"],
                                     additionalContext: "Tech worker", isOnboarded: true)
        let prompt = await service.buildSystemPrompt(profile: profile, contact: nil)
        XCTAssertTrue(prompt.contains("Shreyas"))
        XCTAssertTrue(prompt.contains("calls after 6pm"))
        XCTAssertTrue(prompt.contains(ToneStyle.casual.rawValue))
    }

    func testBuildSystemPromptIncludesContactContext() async {
        let profile = UserProfileDTO(name: "Shreyas", defaultTone: .professional,
                                     casualSignOff: "S", formalSignOff: "Shreyas",
                                     neverCommitTo: [], additionalContext: "", isOnboarded: true)
        let contact = ContactDTO(name: "Alice", relationship: "manager",
                                  preferredTone: .professional, notes: "Q2 planning")
        let prompt = await service.buildSystemPrompt(profile: profile, contact: contact)
        XCTAssertTrue(prompt.contains("Alice"))
        XCTAssertTrue(prompt.contains("manager"))
        XCTAssertTrue(prompt.contains("Q2 planning"))
    }
}
