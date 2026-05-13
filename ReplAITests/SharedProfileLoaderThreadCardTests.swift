import XCTest
@testable import ReplAI

final class SharedProfileLoaderThreadCardTests: XCTestCase {
    private let suiteName = "test.SharedProfileLoader.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private func makeDTO(_ id: String, kind: ThreadKind) -> ThreadContextCardDTO {
        ThreadContextCardDTO(
            threadID: id, threadKind: kind, displayTitle: id,
            participants: [id], facts: ["fact for \(id)"],
            openLoops: [], topics: ["topic"], notes: "",
            lastTriaged: Date(), createdAt: Date()
        )
    }

    func test_loadThreadCard_returnsMatch() throws {
        let dtos = [makeDTO("Alice", kind: .oneOnOne), makeDTO("Friday Crew", kind: .group)]
        defaults.set(try JSONEncoder().encode(dtos), forKey: "thread_context_cards")

        let loader = SharedProfileLoader(suiteName: suiteName)
        let alice = loader.loadThreadCard(threadID: "Alice", kind: .oneOnOne)
        XCTAssertEqual(alice?.threadID, "Alice")
        XCTAssertEqual(alice?.facts, ["fact for Alice"])
    }

    func test_loadThreadCard_compositeKeyDisambiguates() throws {
        // Same threadID, different kind — must return only the matching kind
        let dtos = [makeDTO("Alice", kind: .oneOnOne), makeDTO("Alice", kind: .group)]
        defaults.set(try JSONEncoder().encode(dtos), forKey: "thread_context_cards")

        let loader = SharedProfileLoader(suiteName: suiteName)
        let group = loader.loadThreadCard(threadID: "Alice", kind: .group)
        XCTAssertEqual(group?.threadKind, .group)
    }

    func test_loadThreadCard_noMatch_returnsNil() {
        let loader = SharedProfileLoader(suiteName: suiteName)
        XCTAssertNil(loader.loadThreadCard(threadID: "Unknown", kind: .oneOnOne))
    }
}
