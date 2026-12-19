import Foundation

/// App-Version und Update-Informationen (Issue #8): Anzeige in der Titelleiste
/// und in Settings → Updates. Version/Build kommen aus der Info.plist des
/// App-Bundles (nicht hartkodiert); die "neue Version" wird aus dem signierten
/// Sparkle-Appcast (SUFeedURL) gelesen.
enum AppInfo {

    /// CFBundleShortVersionString, z. B. "0.11.0".
    static var marketingVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    /// CFBundleVersion (Build-Nummer), z. B. "18".
    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
    }

    /// Anzeige-Label, z. B. "0.11.0 (18)".
    static var versionLabel: String {
        "\(marketingVersion) (\(buildNumber))"
    }

    /// Fenstertitel der App, z. B. "Signature2Contact 0.11.0 (18)".
    static var windowTitle: String {
        "Signature2Contact \(versionLabel)"
    }

    /// SUFeedURL aus der Info.plist (Sparkle-Appcast auf main im Repo).
    static var feedURL: URL? {
        guard let string = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String else { return nil }
        return URL(string: string)
    }

    /// Semantischer Versionsvergleich, numerisch pro Komponente:
    /// compareVersions("0.11.0", "0.10.1") == .orderedDescending.
    static func compareVersions(_ a: String, _ b: String) -> ComparisonResult {
        let pa = a.split(separator: ".").compactMap { Int($0) }
        let pb = b.split(separator: ".").compactMap { Int($0) }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x < y ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }
}

/// Parst den Sparkle-Appcast (appcast.xml) — reine Funktion, per Fixture testbar (Issue #8).
enum AppcastParser {

    /// Neuestes Release aus dem Appcast (erstes <item> im Channel).
    struct Release: Equatable {
        let shortVersion: String   // sparkle:shortVersionString
        let build: String          // sparkle:version

        /// Anzeige-Label, z. B. "0.11.0 (18)".
        var label: String { "\(shortVersion) (\(build))" }

        /// Ist dieses Release neuer als die laufende App-Version?
        var isNewerThanCurrent: Bool {
            AppInfo.compareVersions(shortVersion, AppInfo.marketingVersion) == .orderedDescending
        }
    }

    /// Liefert das erste <item> des Appcasts (neuestes Release), sonst nil.
    static func parseLatestRelease(from data: Data) -> Release? {
        let parser = XMLParser(data: data)
        let delegate = AppcastDelegate()
        parser.delegate = delegate
        guard parser.parse() else { return nil }
        return delegate.release
    }

    /// XMLParser-Delegate: liest sparkle:shortVersionString / sparkle:version
    /// des ersten <item> (Namespace-Präfix egal, Vergleich über den lokalen Namen).
    private final class AppcastDelegate: NSObject, XMLParserDelegate {
        private(set) var release: Release?
        private var seenItem = false
        private var inItem = false
        private var text = ""
        private var shortVersion: String?
        private var build: String?

        private static func localName(_ elementName: String) -> String {
            if let colon = elementName.lastIndex(of: ":") {
                return String(elementName[elementName.index(after: colon)...]).lowercased()
            }
            return elementName.lowercased()
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            let name = Self.localName(elementName)
            text = ""
            if name == "item" && !seenItem {
                seenItem = true
                inItem = true
                shortVersion = nil
                build = nil
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, foundCDATA CDString: Data) {
            if let string = String(data: CDString, encoding: .utf8) {
                text += string
            }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let name = Self.localName(elementName)
            if inItem {
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                switch name {
                case "shortversionstring":
                    shortVersion = trimmed
                case "version":
                    build = trimmed
                case "item":
                    inItem = false
                    if let shortVersion, let build {
                        release = Release(shortVersion: shortVersion, build: build)
                    }
                default:
                    break
                }
            }
            text = ""
        }
    }
}

/// Lädt den Sparkle-Appcast (SUFeedURL) und liefert das neueste Release (Issue #8).
enum UpdateFeed {

    /// GET auf den Appcast; nil bei Netzwerkfehler/kein 2xx/Parse-Fehler.
    static func fetchLatestRelease(session: URLSession = .shared, url: URL? = AppInfo.feedURL) async -> AppcastParser.Release? {
        guard let url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        guard let (data, response) = try? await session.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            return nil
        }
        return AppcastParser.parseLatestRelease(from: data)
    }
}
