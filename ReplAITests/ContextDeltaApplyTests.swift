import XCTest
@testable import ReplAI

final class ContextDeltaApplyTests: XCTestCase {
    private func makeCard() -> ThreadContextCard {
        ThreadContextCard(
            threadID: "Alice",
            threadKind: .oneOnOne,
            displayTitle: "Alice",
            participants: ["Alice"],
            facts: ["lives in NYC", "works at Anthropic"],
            openLoops: [
                OpenLoop(id: UUID(), text: "asked if free Saturday", addedDate: Date(timeIntervalSinceNow: -3600)),
                OpenLoop(id: UUID(), text: "owe her dinner", addedDate: Date(timeIntervalSinceNow: -86400))
            ],
            topics: ["climbing"],
            notes: "Terse style.",
            lastTriaged: Date(timeIntervalSince1970: 1_715_000_000),
            createdAt: Date(timeIntervalSince1970: 1_715_000_000)
        )
    }

    func test_apply_addsFactsDedupeCaseInsensitive() {
        let card = makeCard()
        let update = ContextUpdate(factsToAdd: ["LIVES IN NYC", "promoted to staff"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.facts, ["lives in NYC", "works at Anthropic", "promoted to staff"])
    }

    func test_apply_removesFactsCaseInsensitive() {
        let card = makeCard()
        let update = ContextUpdate(factsToRemove: ["LIVES IN NYC"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.facts, ["works at Anthropic"])
    }

    func test_apply_closesLoopBySubstringSingleMatch() {
        let card = makeCard()
        let update = ContextUpdate(openLoopsToClose: ["dinner"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.openLoops.map(\.text), ["asked if free Saturday"])
    }

    func test_apply_closesLoop_zeroMatches_isNoOp() {
        let card = makeCard()
        let update = ContextUpdate(openLoopsToClose: ["nonexistent"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.openLoops.count, 2)
    }

    func test_apply_closesLoop_multiMatch_isNoOp() {
        let card = makeCard()
        // both existing loops contain "e"
        let update = ContextUpdate(openLoopsToClose: ["e"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.openLoops.count, 2)
    }

    func test_apply_addsLoopsWithStampedDate() {
        let card = makeCard()
        let before = Date()
        let update = ContextUpdate(openLoopsToAdd: [LoopAddRequest(text: "confirm dinner spot")])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        let added = card.openLoops.first { $0.text == "confirm dinner spot" }
        XCTAssertNotNil(added)
        XCTAssertGreaterThanOrEqual(added!.addedDate.timeIntervalSince(before), 0)
    }

    func test_apply_notesAppend_withSeparator() {
        let card = makeCard()
        let update = ContextUpdate(notesAppend: "New restaurant suggested.")
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.notes, "Terse style.\n\nNew restaurant suggested.")
    }

    func test_apply_notesAppend_emptyIsNoOp() {
        let card = makeCard()
        let originalNotes = card.notes
        let update = ContextUpdate(notesAppend: "")
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.notes, originalNotes)
    }

    func test_apply_topicsMerge_dedupeCaseInsensitive() {
        let card = makeCard()
        ContextCardUpdater.apply(update: ContextUpdate(), topicsToMerge: ["CLIMBING", "dinner"], to: card)
        XCTAssertEqual(card.topics, ["climbing", "dinner"])
    }

    func test_apply_lastTriagedAlwaysUpdated() {
        let card = makeCard()
        let before = Date()
        ContextCardUpdater.apply(update: ContextUpdate(), topicsToMerge: [], to: card)
        XCTAssertGreaterThanOrEqual(card.lastTriaged.timeIntervalSince(before), 0)
    }

    func test_apply_addFact_leadingWhitespace_dedupesAgainstTrimmed() {
        let card = makeCard()
        let update = ContextUpdate(factsToAdd: ["  lives in NYC"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.facts, ["lives in NYC", "works at Anthropic"])
    }

    func test_apply_addFact_emptyAfterTrim_isSkipped() {
        let card = makeCard()
        let originalCount = card.facts.count
        let update = ContextUpdate(factsToAdd: ["   ", "\n\t"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.facts.count, originalCount)
    }

    func test_apply_addFact_intraDeltaDuplicates_dedupe() {
        let card = makeCard()
        let update = ContextUpdate(factsToAdd: ["NYC bagels", "nyc bagels", "NYC BAGELS"])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.facts.filter { $0.lowercased() == "nyc bagels" }.count, 1)
    }

    func test_apply_removeFact_trimTolerant() {
        let card = makeCard()
        let update = ContextUpdate(factsToRemove: ["  LIVES IN NYC  "])
        ContextCardUpdater.apply(update: update, topicsToMerge: [], to: card)
        XCTAssertEqual(card.facts, ["works at Anthropic"])
    }

    func test_apply_topicsMerge_intraDeltaDuplicatesAndWhitespace() {
        let card = makeCard()
        ContextCardUpdater.apply(update: ContextUpdate(), topicsToMerge: ["  Hiking", "hiking", "HIKING"], to: card)
        XCTAssertEqual(card.topics.filter { $0 == "hiking" }.count, 1)
    }

    func test_inferThreadKind_participantHintTwo_isGroup() {
        XCTAssertEqual(ContextCardUpdater.inferThreadKind(from: [], participantHint: 2), .group)
    }

    func test_inferThreadKind_participantHintOne_isOneOnOne() {
        XCTAssertEqual(ContextCardUpdater.inferThreadKind(from: [], participantHint: 1), .oneOnOne)
    }

    func test_inferThreadKind_singleSender_isOneOnOne() {
        let messages = [
            ConversationMessage(text: "hey", sender: .them),
            ConversationMessage(text: "yo", sender: .me),
            ConversationMessage(text: "free Saturday?", sender: .them)
        ]
        XCTAssertEqual(ContextCardUpdater.inferThreadKind(from: messages), .oneOnOne)
    }

    func test_inferThreadKind_multipleThem_isGroup() {
        let kind = ContextCardUpdater.inferThreadKind(from: [], participantHint: 3)
        XCTAssertEqual(kind, .group)
    }

    func test_selectHeader_topCentered_returnsText() {
        let candidate = ContextCardUpdater.HeaderCandidate(text: "Alice", midX: 0.5, midY: 0.92)
        let other = ContextCardUpdater.HeaderCandidate(text: "Hey", midX: 0.2, midY: 0.4)
        XCTAssertEqual(ContextCardUpdater.selectHeader(from: [candidate, other]), "Alice")
    }

    func test_selectHeader_topButOffCenter_returnsNil() {
        let candidate = ContextCardUpdater.HeaderCandidate(text: "9:41", midX: 0.1, midY: 0.97)
        XCTAssertNil(ContextCardUpdater.selectHeader(from: [candidate]))
    }

    func test_selectHeader_centeredButNotTop_returnsNil() {
        let candidate = ContextCardUpdater.HeaderCandidate(text: "Centered middle", midX: 0.5, midY: 0.5)
        XCTAssertNil(ContextCardUpdater.selectHeader(from: [candidate]))
    }

    func test_selectHeader_statusBarAndTitleTogether_picksTitle() {
        // Realistic iMessage layout: status bar "9:41" is HIGHER midY but off-center;
        // title "Alice" is slightly lower but centered. Must return Alice, not nil.
        let statusBar = ContextCardUpdater.HeaderCandidate(text: "9:41", midX: 0.1, midY: 0.97)
        let title = ContextCardUpdater.HeaderCandidate(text: "Alice", midX: 0.5, midY: 0.92)
        XCTAssertEqual(ContextCardUpdater.selectHeader(from: [statusBar, title]), "Alice")
    }

    func test_detectThread_commaJoinedHeader_isGroupWithParticipants() {
        let result = ContextCardUpdater.detectThread(fromHeader: "Alice, Bob, Carol", contactName: nil)
        XCTAssertEqual(result.kind, .group)
        XCTAssertEqual(result.participants, ["Alice", "Bob", "Carol"])
    }

    func test_detectThread_singleHeaderWithContact_isOneOnOne() {
        let result = ContextCardUpdater.detectThread(fromHeader: "Alice", contactName: "Alice")
        XCTAssertEqual(result.kind, .oneOnOne)
        XCTAssertEqual(result.participants, ["Alice"])
    }

    func test_detectThread_namedGroupNoComma_isOneOnOne() {
        // Without a comma we can't distinguish a named group like "Friday Crew" from a 1:1;
        // default to .oneOnOne. The card UI shows the title regardless.
        let result = ContextCardUpdater.detectThread(fromHeader: "Friday Crew", contactName: nil)
        XCTAssertEqual(result.kind, .oneOnOne)
        XCTAssertEqual(result.participants, ["Friday Crew"])
    }

    func test_detectThread_emptyEverything_returnsEmptyOneOnOne() {
        let result = ContextCardUpdater.detectThread(fromHeader: nil, contactName: nil)
        XCTAssertEqual(result.kind, .oneOnOne)
        XCTAssertEqual(result.participants, [])
    }
}
