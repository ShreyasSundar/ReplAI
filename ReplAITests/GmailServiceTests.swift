import XCTest
@testable import ReplAI

final class GmailServiceTests: XCTestCase {
    private let service = GmailService()

    func testParseMessageListFromJSON() throws {
        let json = """
        {"messages": [{"id": "abc123"}, {"id": "def456"}]}
        """.data(using: .utf8)!
        let ids = try service.parseMessageIDs(from: json)
        XCTAssertEqual(ids, ["abc123", "def456"])
    }

    func testParseMessageListEmptyReturnsEmpty() throws {
        let json = #"{}"#.data(using: .utf8)!
        let ids = try service.parseMessageIDs(from: json)
        XCTAssertTrue(ids.isEmpty)
    }

    func testExtractBodyFromBase64Part() throws {
        let plainText = "Hello this is the email body"
        let encoded = Data(plainText.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")

        let json = """
        {
          "snippet": "Hello this is the email body",
          "payload": {
            "headers": [
              {"name": "Subject", "value": "Test Subject"},
              {"name": "From", "value": "alice@example.com"}
            ],
            "body": {"data": "\(encoded)"}
          }
        }
        """.data(using: .utf8)!

        let message = try service.parseMessage(from: json)
        XCTAssertEqual(message.subject, "Test Subject")
        XCTAssertEqual(message.from, "alice@example.com")
        XCTAssertTrue(message.body.contains("Hello this is"))
    }

    func testFormatForContext() {
        let messages = [
            GmailMessage(subject: "Dinner plans", from: "bob@example.com",
                         snippet: "Are you free Friday?", body: "Are you free Friday?")
        ]
        let formatted = service.formatForContext(messages)
        XCTAssertTrue(formatted.contains("Dinner plans"))
        XCTAssertTrue(formatted.contains("bob@example.com"))
        XCTAssertTrue(formatted.contains("Are you free Friday?"))
    }
}
