import XCTest
@testable import Signature2Contact

final class KeychainManagerTests: XCTestCase {
    private let service = "Signature2Contact.Tests"
    private let account = "testAccount"

    override func tearDown() {
        try? KeychainManager.delete(service: service, account: account)
        super.tearDown()
    }

    func testSaveLoadDelete() throws {
        try KeychainManager.save(service: service, account: account, secret: "sk-test-123")
        XCTAssertEqual(try KeychainManager.load(service: service, account: account), "sk-test-123")

        try KeychainManager.delete(service: service, account: account)
        XCTAssertThrowsError(try KeychainManager.load(service: service, account: account))
    }

    func testSaveOverwritesExisting() throws {
        try KeychainManager.save(service: service, account: account, secret: "sk-old")
        try KeychainManager.save(service: service, account: account, secret: "sk-new")
        XCTAssertEqual(try KeychainManager.load(service: service, account: account), "sk-new")
    }
}
