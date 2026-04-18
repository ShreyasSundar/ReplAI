import XCTest
@testable import ReplAI

final class SharedProfileLoaderTests: XCTestCase {
    private let testSuite = "group.com.PersonalAI.ReplAI.test"
    private var loader: SharedProfileLoader!

    override func setUp() {
        super.setUp()
        // Clear state BEFORE initializing loader
        UserDefaults(suiteName: testSuite)?.removePersistentDomain(forName: testSuite)
        loader = SharedProfileLoader(suiteName: testSuite)
    }

    override func tearDown() {
        super.tearDown()
        UserDefaults(suiteName: testSuite)?.removePersistentDomain(forName: testSuite)
    }

    func testLoadProfileReturnsDefaultWhenEmpty() {
        let profile = loader.loadProfile()
        XCTAssertFalse(profile.isOnboarded)
        XCTAssertEqual(profile.defaultTone, .casual)
    }

    func testLoadProfileReturnsStoredProfile() throws {
        let dto = UserProfileDTO(name: "Shreyas", defaultTone: .professional,
                                  casualSignOff: "S", formalSignOff: "Shreyas",
                                  neverCommitTo: ["calls"], additionalContext: "",
                                  isOnboarded: true)
        let data = try JSONEncoder().encode(dto)
        UserDefaults(suiteName: testSuite)?.set(data, forKey: "user_profile")

        let loaded = loader.loadProfile()
        XCTAssertEqual(loaded.name, "Shreyas")
        XCTAssertEqual(loaded.defaultTone, .professional)
        XCTAssertTrue(loaded.isOnboarded)
    }

    func testLoadContactsReturnsEmptyWhenNone() {
        XCTAssertTrue(loader.loadContacts().isEmpty)
    }

    func testLoadContactsReturnsStoredContacts() throws {
        let contacts = [ContactDTO(name: "Alice", relationship: "manager",
                                    preferredTone: .professional, notes: "Q2")]
        let data = try JSONEncoder().encode(contacts)
        UserDefaults(suiteName: testSuite)?.set(data, forKey: "contacts")

        let loaded = loader.loadContacts()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].name, "Alice")
    }

    func testDetectContactMatchesFirstLine() throws {
        try storeContacts([ContactDTO(name: "Alice", relationship: "friend",
                                       preferredTone: .casual, notes: "")])
        let detected = loader.detectContact(from: "Alice\nHey can we meet tomorrow?")
        XCTAssertEqual(detected?.name, "Alice")
    }

    func testDetectContactMatchesFullNameWithLastName() throws {
        try storeContacts([ContactDTO(name: "Alice", relationship: "friend",
                                       preferredTone: .casual, notes: "")])
        // "Alice Johnson" in OCR should match contact "Alice"
        let detected = loader.detectContact(from: "Alice Johnson\nHey!")
        XCTAssertEqual(detected?.name, "Alice")
    }

    func testDetectContactDoesNotMatchSubstring() throws {
        try storeContacts([ContactDTO(name: "Alice", relationship: "friend",
                                       preferredTone: .casual, notes: "")])
        // "Alicia" contains "Alice" but is a different name — should NOT match
        let detected = loader.detectContact(from: "Alicia\nHello!")
        XCTAssertNil(detected)
    }

    func testDetectContactReturnsNilWhenNoMatch() {
        let detected = loader.detectContact(from: "Unknown Person\nHello!")
        XCTAssertNil(detected)
    }

    func testDetectContactReturnsNilForEmptyFirstLine() throws {
        try storeContacts([ContactDTO(name: "Alice", relationship: "friend",
                                       preferredTone: .casual, notes: "")])
        let detected = loader.detectContact(from: "\nHello!")
        XCTAssertNil(detected)
    }

    func testDetectContactIsCaseInsensitive() throws {
        try storeContacts([ContactDTO(name: "Alice", relationship: "friend",
                                       preferredTone: .casual, notes: "")])
        let detected = loader.detectContact(from: "alice\nHey!")
        XCTAssertEqual(detected?.name, "Alice")
    }

    // MARK: - Helpers

    private func storeContacts(_ contacts: [ContactDTO]) throws {
        let data = try JSONEncoder().encode(contacts)
        UserDefaults(suiteName: testSuite)?.set(data, forKey: "contacts")
    }
}
