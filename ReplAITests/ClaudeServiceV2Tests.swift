import XCTest
@testable import ReplAI

final class ClaudeServiceV2Tests: XCTestCase {
    private var service: ClaudeService!

    override func setUp() {
        super.setUp()
        service = ClaudeService()
    }

    func testParseToolCallFromResponse() async throws {
        let json = """
        {
          "stop_reason": "tool_use",
          "content": [
            {
              "type": "tool_use",
              "id": "toolu_01",
              "name": "web_search",
              "input": {"query": "best Italian restaurant NYC"}
            }
          ]
        }
        """.data(using: .utf8)!

        let parsed = try await service.parseAPIResponse(data: json)
        XCTAssertEqual(parsed.stopReason, "tool_use")
        XCTAssertEqual(parsed.toolCalls.count, 1)
        XCTAssertEqual(parsed.toolCalls[0].name, "web_search")
        XCTAssertEqual(parsed.toolCalls[0].id, "toolu_01")
        XCTAssertEqual(parsed.toolCalls[0].inputJSON["query"] as? String, "best Italian restaurant NYC")
    }

    func testParseEndTurnResponseWithTriageJSON() async throws {
        let triageJSON = #"{"summary":"Coffee tomorrow","urgency":"low","topics":["coffee","scheduling"],"drafts":[{"style":"casual","text":"Sure!"}]}"#
        let escaped = triageJSON.replacingOccurrences(of: "\"", with: "\\\"")
        let json = """
        {
          "stop_reason": "end_turn",
          "content": [{"type": "text", "text": "\(escaped)"}]
        }
        """.data(using: .utf8)!

        let parsed = try await service.parseAPIResponse(data: json)
        XCTAssertEqual(parsed.stopReason, "end_turn")
        XCTAssertTrue(parsed.toolCalls.isEmpty)
        let result = try await service.parseTriageJSON(from: parsed.textContent ?? "")
        XCTAssertEqual(result.summary, "Coffee tomorrow")
        XCTAssertEqual(result.topics, ["coffee", "scheduling"])
    }

    func testParseTriageJSONStripsMarkdownFences() async throws {
        let text = "```json\n{\"summary\":\"Test\",\"urgency\":\"low\",\"topics\":[],\"drafts\":[{\"style\":\"casual\",\"text\":\"Hi\"}]}\n```"
        let result = try await service.parseTriageJSON(from: text)
        XCTAssertEqual(result.summary, "Test")
    }

    func testBuildSystemPromptContainsName() async {
        let profile = UserProfileDTO(name: "Shreyas", defaultTone: .casual, casualSignOff: "S",
                                     formalSignOff: "Shreyas", neverCommitTo: ["calls after 6pm"],
                                     additionalContext: "Tech", isOnboarded: true)
        let prompt = await service.buildSystemPrompt(profile: profile, contact: nil, existingTopics: [])
        XCTAssertTrue(prompt.contains("Shreyas"))
        XCTAssertTrue(prompt.contains("calls after 6pm"))
    }

    func testBuildToolDefinitionsContainsAllFourTools() async {
        let tools = await service.buildToolDefinitions()
        let names = tools.compactMap { ($0 as? [String: Any])?["name"] as? String }
        XCTAssertTrue(names.contains("check_calendar"))
        XCTAssertTrue(names.contains("create_calendar_event"))
        XCTAssertTrue(names.contains("web_search"))
        XCTAssertTrue(names.contains("search_gmail"))
    }
}
