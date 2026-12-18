import XCTest
@testable import Signature2Contact

final class AppSettingsTests: XCTestCase {
    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: "selectedProvider")
        super.tearDown()
    }

    func testDefaultProviderIsMistral() {
        UserDefaults.standard.removeObject(forKey: "selectedProvider")
        XCTAssertEqual(AppSettings.selectedProvider, .mistral)
    }

    func testProviderRoundTrip() {
        AppSettings.selectedProvider = .openAI
        XCTAssertEqual(AppSettings.selectedProvider, .openAI)
        AppSettings.selectedProvider = .mistral
        XCTAssertEqual(AppSettings.selectedProvider, .mistral)
    }
}
