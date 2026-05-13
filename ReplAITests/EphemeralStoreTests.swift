import XCTest
@testable import ReplAI

final class EphemeralStoreTests: XCTestCase {
    private let suiteName = "test.EphemeralStore.\(UUID().uuidString)"
    private var store: EphemeralStore!

    override func setUp() {
        store = EphemeralStore(suiteName: suiteName)
    }

    override func tearDown() {
        store.clear()
        UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
    }

    private func makeResult() -> TriageResult {
        TriageResult(
            summary: "Test",
            urgency: .medium,
            drafts: [DraftReply(style: "casual", text: "Sure!")]
        )
    }

    func test_saveAndLoad_returnsResult() {
        store.save(makeResult())
        XCTAssertNotNil(store.load())
        XCTAssertEqual(store.load()?.result.summary, "Test")
    }

    func test_clear_removesResult() {
        store.save(makeResult())
        store.clear()
        XCTAssertNil(store.load())
    }

    func test_load_expiredResult_returnsNil() throws {
        let expired = EphemeralTriageResult(
            result: makeResult(),
            timestamp: Date(timeIntervalSinceNow: -25 * 3600)
        )
        let data = try JSONEncoder().encode(expired)
        UserDefaults(suiteName: suiteName)?.set(data, forKey: "latest_triage_result")
        XCTAssertNil(store.load())
    }

    func test_save_overwritesPreviousResult() {
        let first = TriageResult(summary: "First", urgency: .low, drafts: [])
        let second = TriageResult(summary: "Second", urgency: .high, drafts: [])
        store.save(first)
        store.save(second)
        XCTAssertEqual(store.load()?.result.summary, "Second")
    }
}
