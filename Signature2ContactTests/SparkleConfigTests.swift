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
}
