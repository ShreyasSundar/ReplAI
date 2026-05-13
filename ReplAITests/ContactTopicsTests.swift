import XCTest
@testable import ReplAI

final class ContactTopicsTests: XCTestCase {
    private let suiteName = "test.ContactTopics.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func test_contactTopicsDTO_roundTrip() throws {
        let dto = ContactTopicsDTO(contactName: "Alice", topics: ["work", "travel"])
        let data = try JSONEncoder().encode([dto])
        let decoded = try JSONDecoder().decode([ContactTopicsDTO].self, from: data)
        XCTAssertEqual(decoded.first?.contactName, "Alice")
        XCTAssertEqual(decoded.first?.topics, ["work", "travel"])
    }

    func test_loadTopics_returnsTopicsForContact() throws {
        let dto = ContactTopicsDTO(contactName: "Bob", topics: ["sports", "music"])
        defaults.set(try JSONEncoder().encode([dto]), forKey: "contact_topics")
        let loader = SharedProfileLoader(suiteName: suiteName)
        XCTAssertEqual(loader.loadTopics(for: "Bob"), ["sports", "music"])
    }

    func test_loadTopics_unknownContact_returnsEmpty() {
        let loader = SharedProfileLoader(suiteName: suiteName)
        XCTAssertEqual(loader.loadTopics(for: "Unknown"), [])
    }

    func test_triageResult_decodesTopics() throws {
        let json = """
        {"summary":"test","urgency":"low","topics":["cooking","travel"],
         "drafts":[{"style":"casual","text":"Sure!"}]}
        """.data(using: .utf8)!
        let result = try JSONDecoder().decode(TriageResult.self, from: json)
        XCTAssertEqual(result.topics, ["cooking", "travel"])
    }
}
