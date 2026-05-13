import Foundation
import os

enum ContextCardUpdater {
    private static let log = Logger(subsystem: "com.PersonalAI.ReplAI", category: "ctxupd")

    struct HeaderCandidate {
        let text: String
        let midX: Double
        let midY: Double
    }

    #if !REPLAI_EXTENSION
    static func apply(update: ContextUpdate, topicsToMerge: [String], to card: ThreadContextCard) {
        // 1. Remove facts (case-insensitive exact)
        let toRemove = Set(update.factsToRemove.map { $0.lowercased() })
        card.facts.removeAll { toRemove.contains($0.lowercased()) }

        // 2. Close loops (case-insensitive substring; unique match only)
        for closeText in update.openLoopsToClose {
            let needle = closeText.lowercased()
            let matches = card.openLoops.enumerated().filter { $0.element.text.lowercased().contains(needle) }
            if matches.count == 1 {
                card.openLoops.remove(at: matches[0].offset)
            } else {
                log.info("close-loop skipped: \(matches.count, privacy: .public) matches for '\(closeText, privacy: .public)'")
            }
        }

        // 3. Add facts (case-insensitive dedupe)
        let existingFactsLowered = Set(card.facts.map { $0.lowercased() })
        for fact in update.factsToAdd where !existingFactsLowered.contains(fact.lowercased()) {
            card.facts.append(fact)
        }

        // 4. Add open loops (stamp date here)
        for req in update.openLoopsToAdd {
            card.openLoops.append(OpenLoop(text: req.text, addedDate: Date()))
        }

        // 5. Notes append
        if !update.notesAppend.isEmpty {
            card.notes = card.notes.isEmpty ? update.notesAppend : "\(card.notes)\n\n\(update.notesAppend)"
        }

        // 6. Topics merge
        let existingTopicsLowered = Set(card.topics.map { $0.lowercased() })
        for topic in topicsToMerge where !existingTopicsLowered.contains(topic.lowercased()) {
            card.topics.append(topic.lowercased())
        }

        card.lastTriaged = Date()
    }
    #endif

    static func inferThreadKind(from messages: [ConversationMessage], participantHint: Int = 0) -> ThreadKind {
        if participantHint >= 2 { return .group }
        return .oneOnOne
    }

    static func selectHeader(from candidates: [HeaderCandidate]) -> String? {
        let topBand = candidates.filter { $0.midY > 0.85 }
        guard let top = topBand.max(by: { $0.midY < $1.midY }) else { return nil }
        guard top.midX >= 0.3 && top.midX <= 0.7 else { return nil }
        let trimmed = top.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
