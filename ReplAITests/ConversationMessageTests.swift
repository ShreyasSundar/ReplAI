import XCTest
@testable import ReplAI

final class ConversationMessageTests: XCTestCase {
    func test_formatTranscript_alternatesSenders() {
        let messages: [ConversationMessage] = [
            ConversationMessage(text: "Hey are you free?", sender: .them),
            ConversationMessage(text: "Yes, what's up?", sender: .me),
            ConversationMessage(text: "Can we meet at 3?", sender: .them),
        ]
        let transcript = ConversationMessage.formatTranscript(messages)
        XCTAssertEqual(transcript, "Them: Hey are you free?\nMe: Yes, what's up?\nThem: Can we meet at 3?")
    }

    func test_formatTranscript_empty_returnsEmpty() {
        XCTAssertEqual(ConversationMessage.formatTranscript([]), "")
    }

    func test_senderClassification_rightJustified_isMe() {
        XCTAssertEqual(ConversationMessage.Sender.classify(normalizedMidX: 0.7), .me)
    }

    func test_senderClassification_leftJustified_isThem() {
        XCTAssertEqual(ConversationMessage.Sender.classify(normalizedMidX: 0.3), .them)
    }

    func test_senderClassification_center_isThem() {
        XCTAssertEqual(ConversationMessage.Sender.classify(normalizedMidX: 0.5), .them)
    }
}
