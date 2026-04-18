import XCTest
@testable import ReplAI

final class ClaudeServiceTests: XCTestCase {
    private var service: ClaudeService!

    override func setUp() {
        super.setUp()
        service = ClaudeService()
    }

    func testParseValidResponse() async throws {
        let json = """
        {
          "content": [
            {
              "text": "{\\"summary\\": \\"They want coffee tomorrow\\", \\"urgency\\": \\"medium\\", \\"drafts\\": [{\\"style\\": \\"casual\\", \\"text\\": \\"Sure!\\"}, {\\"style\\": \\"formal\\", \\"text\\": \\"Yes, that works.\\"}, {\\"style\\": \\"brief\\", \\"text\\": \\"Ok.\\"}]}"
            }
          ]
        }
        """
        let data = json.data(using: .utf8)!
        let result = try await service.parseResponse(data)
        XCTAssertEqual(result.summary, "They want coffee tomorrow")
        XCTAssertEqual(result.urgency, .medium)
        XCTAssertEqual(result.drafts.count, 3)
        XCTAssertEqual(result.drafts[0].style, "casual")
    }

    func testParseResponseStripsMarkdownFences() async throws {
        let json = """
        {
          "content": [
            {
              "text": "```json\\n{\\"summary\\": \\"Test\\", \\"urgency\\": \\"low\\", \\"drafts\\": [{\\"style\\": \\"casual\\", \\"text\\": \\"Hi\\"}]}\\n```"
            }
          ]
        }
        """
        let data = json.data(using: .utf8)!
        let result = try await service.parseResponse(data)
        XCTAssertEqual(result.summary, "Test")
        XCTAssertEqual(result.urgency, .low)
    }

    func testParseResponseThrowsOnMalformedJSON() async {
        let data = "not json".data(using: .utf8)!
        do {
            _ = try await service.parseResponse(data)
            XCTFail("Expected parseError to be thrown")
        } catch {
            XCTAssertEqual(error as? ClaudeError, ClaudeError.parseError)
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
