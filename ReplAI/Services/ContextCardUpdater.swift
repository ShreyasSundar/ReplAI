import Foundation
import os

enum ContextCardUpdater {
    private static let log = Logger(subsystem: "com.PersonalAI.ReplAI", category: "ctxupd")

    struct HeaderCandidate {
        let text: String
        let midX: Double
        let midY: Double
    }

    /// Mutates `card` in place; caller's ModelContext picks up the changes.
    #if !REPLAI_EXTENSION
    static func apply(update: ContextUpdate, topicsToMerge: [String], to card: ThreadContextCard) {
        // 1. Remove facts (case-insensitive exact, trim-tolerant)
        let toRemove = Set(update.factsToRemove.map { normalize($0) })
        card.facts.removeAll { toRemove.contains(normalize($0)) }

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

        // 3. Add facts (trim, skip empty, case-insensitive dedupe within delta + against card)
        var seen = Set(card.facts.map { normalize($0) })
        for fact in update.factsToAdd {
            let trimmed = fact.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = trimmed.lowercased()
            guard !trimmed.isEmpty, !seen.contains(key) else { continue }
            card.facts.append(trimmed)
            seen.insert(key)
        }

        // 4. Add open loops (stamp date here)
        for req in update.openLoopsToAdd {
            card.openLoops.append(OpenLoop(text: req.text, addedDate: Date()))
        }

        // 5. Notes append
        if !update.notesAppend.isEmpty {
            card.notes = card.notes.isEmpty ? update.notesAppend : "\(card.notes)\n\n\(update.notesAppend)"
        }

        // 6. Topics merge (trim, skip empty, dedupe within delta + against card, stored lowercased)
        var seenTopics = Set(card.topics.map { normalize($0) })
        for topic in topicsToMerge {
            let key = normalize(topic)
            guard !key.isEmpty, !seenTopics.contains(key) else { continue }
            card.topics.append(key)
            seenTopics.insert(key)
        }

        card.lastTriaged = Date()
    }
    #endif

    private static func normalize(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func inferThreadKind(from messages: [ConversationMessage], participantHint: Int = 0) -> ThreadKind {
        if participantHint >= 2 { return .group }
        return .oneOnOne
    }

    // midY uses strict `>` (top ~15%) while midX uses inclusive bounds — asymmetric on purpose;
    // OCR floats rarely land exactly on .85 so the practical difference is nil.
    static func selectHeader(from candidates: [HeaderCandidate]) -> String? {
        let topBand = candidates.filter { $0.midY > 0.85 }
        guard let top = topBand.max(by: { $0.midY < $1.midY }) else { return nil }
        guard top.midX >= 0.3 && top.midX <= 0.7 else { return nil }
        let trimmed = top.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
