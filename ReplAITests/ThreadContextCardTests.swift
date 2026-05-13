import XCTest
@testable import ReplAI

final class ThreadContextCardTests: XCTestCase {
    func test_threadKind_rawValueRoundTrip() {
        XCTAssertEqual(ThreadKind(rawValue: "oneOnOne"), .oneOnOne)
        XCTAssertEqual(ThreadKind(rawValue: "group"), .group)
        XCTAssertEqual(ThreadKind.oneOnOne.rawValue, "oneOnOne")
        XCTAssertEqual(ThreadKind.group.rawValue, "group")
    }

    func test_openLoop_codableRoundTrip() throws {
        let loop = OpenLoop(id: UUID(), text: "asked if free Saturday", addedDate: Date(timeIntervalSince1970: 1_715_000_000))
        let data = try JSONEncoder().encode(loop)
        let decoded = try JSONDecoder().decode(OpenLoop.self, from: data)
        XCTAssertEqual(decoded.id, loop.id)
        XCTAssertEqual(decoded.text, loop.text)
        XCTAssertEqual(decoded.addedDate, loop.addedDate)
    }

    func test_dto_codableRoundTrip() throws {
        let dto = ThreadContextCardDTO(
            threadID: "Friday Crew",
            threadKind: .group,
            displayTitle: "Friday Crew",
            participants: ["Alice", "Bob"],
            facts: ["Bob hosts most weekends"],
            openLoops: [OpenLoop(id: UUID(), text: "planning trip", addedDate: Date())],
            topics: ["travel", "weekend"],
            notes: "Bob is the planner.",
            lastTriaged: Date(),
            createdAt: Date()
        )
        let data = try JSONEncoder().encode(dto)
        let decoded = try JSONDecoder().decode(ThreadContextCardDTO.self, from: data)
        XCTAssertEqual(decoded.threadID, "Friday Crew")
        XCTAssertEqual(decoded.threadKind, .group)
        XCTAssertEqual(decoded.participants, ["Alice", "Bob"])
        XCTAssertEqual(decoded.facts, ["Bob hosts most weekends"])
        XCTAssertEqual(decoded.openLoops.first?.text, "planning trip")
        XCTAssertEqual(decoded.notes, "Bob is the planner.")
    }

    func test_pendingUpdate_codableRoundTrip() throws {
        let update = PendingThreadCardUpdate(
            threadID: "Alice",
            threadKind: .oneOnOne,
            displayTitle: "Alice",
            participants: ["Alice"],
            topicsToMerge: ["climbing"],
            contextUpdate: nil
        )
        let data = try JSONEncoder().encode(update)
        let decoded = try JSONDecoder().decode(PendingThreadCardUpdate.self, from: data)
        XCTAssertEqual(decoded.threadID, "Alice")
        XCTAssertEqual(decoded.threadKind, .oneOnOne)
        XCTAssertEqual(decoded.topicsToMerge, ["climbing"])
    }
}
