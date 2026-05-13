import Foundation

struct ConversationMessage: Sendable {
    enum Sender: Equatable, Sendable {
        case me, them

        // Vision bounding boxes use normalized coords, origin bottom-left.
        // Right-side bubbles (midX > 0.55) are the user's sent messages.
        static func classify(normalizedMidX: Double) -> Sender {
            normalizedMidX > 0.55 ? .me : .them
        }
    }

    let text: String
    let sender: Sender

    static func formatTranscript(_ messages: [ConversationMessage]) -> String {
        messages.map { ($0.sender == .me ? "Me" : "Them") + ": " + $0.text }
                .joined(separator: "\n")
    }
}
