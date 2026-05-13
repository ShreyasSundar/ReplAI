import XCTest
import SwiftData
@testable import ReplAI

@MainActor
final class ContextCardMigrationTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private let guardKey = "test.migrated_to_thread_cards_v1.\(UUID().uuidString)"
    private var defaults: UserDefaults!

    override func setUp() async throws {
        let cfg = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: ContactTopics.self, ThreadContextCard.self, configurations: cfg)
        context = container.mainContext
        defaults = UserDefaults(suiteName: "test.\(UUID().uuidString)")!
        defaults.removeObject(forKey: guardKey)
    }

    func test_migrate_movesTopicsToCards() throws {
        let now = Date()
        context.insert(ContactTopics(contactName: "Alice", topics: ["climbing", "work"]))
        context.insert(ContactTopics(contactName: "Bob", topics: ["dinner"]))
        try context.save()

        ContextCardMigrator(defaults: defaults, guardKey: guardKey).migrate(context: context)

        let descriptor = FetchDescriptor<ThreadContextCard>()
        let cards = try context.fetch(descriptor)
        XCTAssertEqual(cards.count, 2)
        let alice = cards.first { $0.threadID == "Alice" }
        XCTAssertNotNil(alice)
        XCTAssertEqual(alice?.threadKind, .oneOnOne)
        XCTAssertEqual(alice?.topics, ["climbing", "work"])
        XCTAssertGreaterThanOrEqual(alice?.lastTriaged.timeIntervalSince(now) ?? -1, -1)

        let remainingTopics = try context.fetch(FetchDescriptor<ContactTopics>())
        XCTAssertTrue(remainingTopics.isEmpty)

        XCTAssertTrue(defaults.bool(forKey: guardKey))
    }

    func test_migrate_idempotent_secondRunIsNoOp() throws {
        context.insert(ContactTopics(contactName: "Alice", topics: ["x"]))
        try context.save()

        let migrator = ContextCardMigrator(defaults: defaults, guardKey: guardKey)
        migrator.migrate(context: context)
        // Insert another row manually — it should NOT be migrated on the second run
        context.insert(ContactTopics(contactName: "Carol", topics: ["y"]))
        try context.save()
        migrator.migrate(context: context)

        let cards = try context.fetch(FetchDescriptor<ThreadContextCard>())
        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards.first?.threadID, "Alice")
    }

    func test_migrate_skipsExistingCardWithSameKey() throws {
        // Pre-existing card; ContactTopics for same contact should not duplicate
        context.insert(ThreadContextCard(threadID: "Alice", threadKind: .oneOnOne, displayTitle: "Alice", participants: ["Alice"], topics: ["existing"]))
        context.insert(ContactTopics(contactName: "Alice", topics: ["new"]))
        try context.save()

        ContextCardMigrator(defaults: defaults, guardKey: guardKey).migrate(context: context)

        let cards = try context.fetch(FetchDescriptor<ThreadContextCard>())
        XCTAssertEqual(cards.count, 1)
        // Existing card retained — migrator does NOT overwrite or merge
        XCTAssertEqual(cards.first?.topics, ["existing"])

        // ContactTopics row was still deleted (migrated away)
        let topics = try context.fetch(FetchDescriptor<ContactTopics>())
        XCTAssertTrue(topics.isEmpty)
    }
}
