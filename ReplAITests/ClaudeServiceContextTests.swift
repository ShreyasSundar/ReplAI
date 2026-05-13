import XCTest
@testable import ReplAI

final class ClaudeServiceContextTests: XCTestCase {
    private func sampleProfile() -> UserProfileDTO {
        UserProfileDTO(
            name: "Shreyas",
            defaultTone: .casual,
            casualSignOff: "cheers",
            formalSignOff: "best",
            neverCommitTo: ["weddings"],
            additionalContext: "",
            isOnboarded: true
        )
    }

    func test_systemPrompt_includesCardBlock_whenCardPresent() async {
        let svc = ClaudeService()
        let dto = ThreadContextCardDTO(
            threadID: "Friday Crew",
            threadKind: .group,
            displayTitle: "Friday Crew",
            participants: ["Alice", "Bob"],
            facts: ["Bob hosts most weekends"],
            openLoops: [OpenLoop(id: UUID(), text: "planning trip", addedDate: Date(timeIntervalSince1970: 1_715_000_000))],
            topics: ["travel"],
            notes: "Bob is the planner.",
            lastTriaged: Date(),
            createdAt: Date()
        )
        let prompt = await svc.buildSystemPrompt(profile: sampleProfile(), contact: nil, existingTopics: [], card: dto)
        XCTAssertTrue(prompt.contains("THREAD CONTEXT"))
        XCTAssertTrue(prompt.contains("Bob hosts most weekends"))
        XCTAssertTrue(prompt.contains("planning trip"))
        XCTAssertTrue(prompt.contains("Bob is the planner."))
    }

    func test_systemPrompt_omitsBlock_whenCardNil() async {
        let svc = ClaudeService()
        let prompt = await svc.buildSystemPrompt(profile: sampleProfile(), contact: nil, existingTopics: [], card: nil)
        XCTAssertFalse(prompt.contains("THREAD CONTEXT"))
    }

    func test_systemPrompt_omitsEmptySubsections() async {
        let svc = ClaudeService()
        let dto = ThreadContextCardDTO(
            threadID: "Alice",
            threadKind: .oneOnOne,
            displayTitle: "Alice",
            participants: ["Alice"],
            facts: [],
            openLoops: [],
            topics: ["climbing"],
            notes: "",
            lastTriaged: Date(),
            createdAt: Date()
        )
        let prompt = await svc.buildSystemPrompt(profile: sampleProfile(), contact: nil, existingTopics: [], card: dto)
        XCTAssertTrue(prompt.contains("THREAD CONTEXT"))
        XCTAssertFalse(prompt.contains("Facts:\n"))      // no facts section header when empty
        XCTAssertFalse(prompt.contains("Open loops"))
        XCTAssertFalse(prompt.contains("Notes:\n"))
        XCTAssertTrue(prompt.contains("Recent topics: climbing"))
    }
}
