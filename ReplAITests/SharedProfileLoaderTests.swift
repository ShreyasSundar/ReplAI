import XCTest
@testable import ReplAI

final class SharedProfileLoaderTests: XCTestCase {
    private let testSuite = "group.com.PersonalAI.ReplAI.test"
    private var loader: SharedProfileLoader!

    override func setUp() {
        super.setUp()
        loader = SharedProfileLoader(suiteName: testSuite)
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
        let contacts = [ContactDTO(name: "Alice", relationship: "friend",
                                    preferredTone: .casual, notes: "")]
        let data = try JSONEncoder().encode(contacts)
        UserDefaults(suiteName: testSuite)?.set(data, forKey: "contacts")

        let ocrText = "Alice\nHey can we meet tomorrow?"
        let detected = loader.detectContact(from: ocrText)
        XCTAssertEqual(detected?.name, "Alice")
    }

    func testDetectContactReturnsNilWhenNoMatch() {
        let ocrText = "Unknown Person\nHello!"
        XCTAssertNil(loader.detectContact(from: ocrText))
    }
}
