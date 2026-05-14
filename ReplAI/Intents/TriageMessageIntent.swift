import AppIntents
import UIKit

struct TriageMessageIntent: AppIntent {
    static var title: LocalizedStringResource = "Triage Message"
    static var description = IntentDescription(
        "OCR a message screenshot and get reply drafts from Claude. The top draft is copied to your clipboard."
    )

    @Parameter(title: "Screenshot", inputConnectionBehavior: .connectToPreviousIntentResult)
    var screenshot: IntentFile

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = screenshot.data
        guard let image = UIImage(data: data) else { throw TriageIntentError.invalidImage }

        let ocr = OCRService()
        async let messagesAsync = ocr.extractMessages(from: image)
        async let headerAsync = ocr.extractThreadHeader(from: image)
        let rawMessages = try await messagesAsync
        let header = try await headerAsync

        let cleanMessages = rawMessages.map {
            ConversationMessage(
                text: $0.text.unicodeScalars.filter { $0.isASCII }.map { Character($0) }.reduce("") { $0 + String($1) },
                sender: $0.sender
            )
        }
        guard !cleanMessages.isEmpty else { throw TriageIntentError.noText }

        let loader = SharedProfileLoader()
        let joined = cleanMessages.map(\.text).joined(separator: "\n")
        let contact = loader.detectContact(from: joined)

        let threadID = header ?? contact?.name ?? "Unknown"
        let participants = contact.map { [$0.name] } ?? (header.map { [$0] } ?? [])
        let kind: ThreadKind = ContextCardUpdater.inferThreadKind(from: cleanMessages, participantHint: participants.count)
        let card = loader.loadThreadCard(threadID: threadID, kind: kind)

        EphemeralStore().clear()
        let result = try await ClaudeService().triage(
            messages: cleanMessages,
            profile: loader.loadProfile(),
            contact: contact,
            existingTopics: card?.topics ?? [],
            card: card
        )
        EphemeralStore().save(result)

        let pending = PendingThreadCardUpdate(
            threadID: threadID,
            threadKind: kind,
            displayTitle: header ?? threadID,
            participants: participants,
            topicsToMerge: result.topics,
            contextUpdate: result.contextUpdate
        )
        if let pendingData = try? JSONEncoder().encode(pending) {
            UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")?
                .set(pendingData, forKey: "pending_thread_card_update")
        }

        let topDraft = result.drafts.first?.text ?? ""
        if !topDraft.isEmpty {
            let defaults = UserDefaults(suiteName: "group.com.PersonalAI.ReplAI")
            defaults?.set(topDraft, forKey: "pending_draft_copy")
            defaults?.synchronize()
        }

        return .result(dialog: IntentDialog(topDraft.isEmpty
            ? "No drafts generated — open ReplAI to check."
            : "Draft ready. Open ReplAI once and it'll be on your clipboard."
        ))
    }
}

enum TriageIntentError: Error, CustomLocalizedStringResourceConvertible {
    case invalidImage
    case noText

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .invalidImage: return "Could not load the screenshot."
        case .noText: return "Could not extract any text from the screenshot."
        }
    }
}
