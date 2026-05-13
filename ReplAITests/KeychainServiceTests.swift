import XCTest
@testable import ReplAI

final class KeychainServiceTests: XCTestCase {
    private let testKey = "test.keychain.token.\(UUID().uuidString)"

    override func tearDown() {
        super.tearDown()
        try? KeychainService.delete(key: testKey)
    }

    func testSaveAndRetrieve() throws {
        try KeychainService.save(key: testKey, value: "my-secret-token")
        let retrieved = try KeychainService.retrieve(key: testKey)
        XCTAssertEqual(retrieved, "my-secret-token")
    }

    func testOverwrite() throws {
        try KeychainService.save(key: testKey, value: "first")
        try KeychainService.save(key: testKey, value: "second")
        let retrieved = try KeychainService.retrieve(key: testKey)
        XCTAssertEqual(retrieved, "second")
    }

    func testRetrieveMissingKeyThrows() {
        XCTAssertThrowsError(try KeychainService.retrieve(key: testKey)) { error in
            XCTAssertEqual(error as? KeychainError, .notFound)
        }
    }

    func testDelete() throws {
        try KeychainService.save(key: testKey, value: "token")
        try KeychainService.delete(key: testKey)
        XCTAssertThrowsError(try KeychainService.retrieve(key: testKey))
    }
}
