import XCTest
@testable import Signature2Contact

/// Issue #6 (Sparkle-Auto-Updates): prüft, dass Feed-URL und öffentlicher
/// EdDSA-Key im gebauten App-Bundle (Info.plist) landen und Sparkle.framework
/// eingebettet ist. Der private Key darf nirgends im Bundle/Repo landen —
/// das wird hier bewusst nicht geprüft (er ist lokal in Keychain + ~/SparkleKeys).
final class SparkleConfigTests: XCTestCase {

    func testFeedURLAndPublicKeyPresentInAppBundleInfoPlist() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertEqual(info["SUFeedURL"] as? String,
                       "https://raw.githubusercontent.com/reneschiller/signature2contact/main/appcast.xml")
        XCTAssertEqual(info["SUPublicEDKey"] as? String,
                       "ktcxNIOtCkWebJnkJ+nDoP7cNol4hPbKiLddpj4HyzI=")
    }

    func testSparkleFrameworkEmbeddedInAppBundle() {
        let path = Bundle.main.privateFrameworksPath?.appending("/Sparkle.framework") ?? ""
        XCTAssertTrue(FileManager.default.fileExists(atPath: path),
                      "Sparkle.framework fehlt in Contents/Frameworks: \(path)")
    }

    func testPrivateKeyNotInAppBundle() {
        // Der private Signing-Key darf niemals im App-Bundle liegen (nur lokal:
        // ~/SparkleKeys + Keychain). Wir prüfen stellvertretend, dass keine
        // .pem-Datei im Bundle existiert.
        let bundlePath = Bundle.main.bundlePath
        var pemFiles: [String] = []
        if let enumerator = FileManager.default.enumerator(atPath: bundlePath) {
            for case let file as String in enumerator where file.hasSuffix(".pem") {
                pemFiles.append(file)
            }
        }
        XCTAssertTrue(pemFiles.isEmpty, "PEM-Dateien im App-Bundle gefunden: \(pemFiles)")
    }

    // MARK: - Issue #8: AppInfo (Version aus der Info.plist) + AppcastParser

    func testAppInfoReadsVersionAndBuildFromAppBundle() {
        // Test-Host ist die App — Bundle.main ist damit das App-Bundle.
        let versionParts = AppInfo.marketingVersion.split(separator: ".").compactMap { Int($0) }
        XCTAssertEqual(versionParts.count, 3, "marketingVersion: \(AppInfo.marketingVersion)")
        XCTAssertTrue(Int(AppInfo.buildNumber) != nil, "buildNumber: \(AppInfo.buildNumber)")
        XCTAssertEqual(AppInfo.versionLabel, "\(AppInfo.marketingVersion) (\(AppInfo.buildNumber))")
        XCTAssertEqual(AppInfo.windowTitle, "Signature2Contact \(AppInfo.versionLabel)")
        XCTAssertEqual(AppInfo.feedURL?.absoluteString,
                       "https://raw.githubusercontent.com/reneschiller/signature2contact/main/appcast.xml")
    }

    func testCompareVersionsIsNumericPerComponent() {
        XCTAssertEqual(AppInfo.compareVersions("0.11.0", "0.10.1"), .orderedDescending)
        XCTAssertEqual(AppInfo.compareVersions("0.10.1", "0.10.1"), .orderedSame)
        XCTAssertEqual(AppInfo.compareVersions("0.9.0", "0.10.0"), .orderedAscending)
        XCTAssertEqual(AppInfo.compareVersions("1.0.0", "0.99.9"), .orderedDescending)
        XCTAssertEqual(AppInfo.compareVersions("0.10", "0.10.0"), .orderedSame)
    }

    private func appcastFixture() -> Data {
        """
        <?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
          <channel>
            <title>Signature2Contact Updates</title>
            <item>
              <title>Version 0.11.0</title>
              <sparkle:shortVersionString>0.11.0</sparkle:shortVersionString>
              <sparkle:version>18</sparkle:version>
              <enclosure url="https://example.invalid/v0.11.0.zip" sparkle:edSignature="abc=" length="123"
                         type="application/octet-stream" sparkle:version="18" sparkle:shortVersionString="0.11.0"/>
            </item>
            <item>
              <title>Version 0.10.1</title>
              <sparkle:shortVersionString>0.10.1</sparkle:shortVersionString>
              <sparkle:version>17</sparkle:version>
            </item>
          </channel>
        </rss>
        """.data(using: .utf8)!
    }

    func testAppcastParserTakesFirstItemAsLatestRelease() {
        let release = AppcastParser.parseLatestRelease(from: appcastFixture())
        XCTAssertEqual(release, AppcastParser.Release(shortVersion: "0.11.0", build: "18"))
        XCTAssertEqual(release?.label, "0.11.0 (18)")
    }

    func testAppcastParserReturnsNilForInvalidOrEmptyXML() {
        XCTAssertNil(AppcastParser.parseLatestRelease(from: Data()))
        XCTAssertNil(AppcastParser.parseLatestRelease(from: "kein xml".data(using: .utf8)!))
        let noItem = """
        <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
          <channel><title>t</title></channel>
        </rss>
        """.data(using: .utf8)!
        XCTAssertNil(AppcastParser.parseLatestRelease(from: noItem))
    }

    func testReleaseIsNewerThanCurrentComparison() {
        XCTAssertTrue(AppcastParser.Release(shortVersion: "999.0.0", build: "1").isNewerThanCurrent)
        XCTAssertFalse(AppcastParser.Release(shortVersion: "0.0.1", build: "1").isNewerThanCurrent)
        XCTAssertFalse(AppcastParser.Release(shortVersion: AppInfo.marketingVersion, build: AppInfo.buildNumber).isNewerThanCurrent)
    }
}
