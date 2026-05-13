import XCTest
@testable import ReplAI

final class ContextUpdateTests: XCTestCase {
    func test_decode_fullPayload() throws {
        let json = """
        {
          "summary": "Group planning trip",
          "urgency": "medium",
          "topics": ["travel"],
          "drafts": [{"style": "casual", "text": "Sounds good!"}],
          "context_update": {
            "facts_to_add": ["Bob hosts"],
            "facts_to_remove": ["stale fact"],
            "open_loops_to_add": [{"text": "confirm dates"}],
            "open_loops_to_close": ["pick a date"],
            "notes_append": "New restaurant suggested."
          }
        }
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(TriageResult.self, from: json)
        XCTAssertEqual(result.contextUpdate?.factsToAdd, ["Bob hosts"])
        XCTAssertEqual(result.contextUpdate?.factsToRemove, ["stale fact"])
        XCTAssertEqual(result.contextUpdate?.openLoopsToAdd.first?.text, "confirm dates")
        XCTAssertEqual(result.contextUpdate?.openLoopsToClose, ["pick a date"])
        XCTAssertEqual(result.contextUpdate?.notesAppend, "New restaurant suggested.")
    }

    func test_decode_missingContextUpdate_isNil() throws {
        let json = """
        {"summary":"x","urgency":"low","topics":[],"drafts":[]}
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(TriageResult.self, from: json)
        XCTAssertNil(result.contextUpdate)
    }

    func test_decode_partialContextUpdate_fillsEmpties() throws {
        let json = """
        {"summary":"x","urgency":"low","topics":[],"drafts":[],
         "context_update":{"facts_to_add":["only this"]}}
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(TriageResult.self, from: json)
        XCTAssertEqual(result.contextUpdate?.factsToAdd, ["only this"])
        XCTAssertEqual(result.contextUpdate?.factsToRemove, [])
        XCTAssertEqual(result.contextUpdate?.openLoopsToAdd, [])
        XCTAssertEqual(result.contextUpdate?.openLoopsToClose, [])
        XCTAssertEqual(result.contextUpdate?.notesAppend, "")
    }
}
