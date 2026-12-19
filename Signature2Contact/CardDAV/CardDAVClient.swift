import Foundation

/// CardDAV-Client für iCloud Kontakte (contacts.icloud.com).
/// Flow (Spec §8): GET .well-known/carddav → principal → addressbook-home-set
/// → addressbook → bestehende Kontakte laden → Duplikat prüfen → PUT <uuid>.vcf.
/// Auth: HTTP Basic mit Apple-ID + app-spezifischem Passwort.
struct CardDAVClient {
    static let baseURL = URL(string: "https://contacts.icloud.com")!

    /// PROPFIND-Body, der alle nötigen Properties anfragt (Server ignorieren
    /// unpassende Props in der jeweiligen propstat).
    static let propfindBody: Data = """
    <?xml version="1.0" encoding="UTF-8"?>
    <D:propfind xmlns:D="DAV:" xmlns:card="urn:ietf:params:xml:ns:carddav">
      <D:prop>
        <D:resourcetype/>
        <D:getetag/>
        <D:current-user-principal/>
        <D:addressbook-home-set/>
        <card:address-data/>
      </D:prop>
    </D:propfind>
    """.data(using: .utf8)!

    let appleId: String
    let appPassword: String
    let session: URLSession

    init(appleId: String, appPassword: String, session: URLSession = .shared) {
        self.appleId = appleId
        self.appPassword = appPassword
        self.session = session
    }

    var basicAuthHeader: String {
        "Basic " + Data("\(appleId):\(appPassword)".utf8).base64EncodedString()
    }

    /// Baut eine authentifizierte Anfrage. `ifMatch` setzt den If-Match-Header
    /// (optimistic locking beim Update einer bestehenden vCard, Spec §8 Punkt 6).
    func makeRequest(url: URL, method: String, body: Data? = nil, contentType: String? = nil, depth: Int? = nil, ifMatch: String? = nil) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 60
        request.setValue(basicAuthHeader, forHTTPHeaderField: "Authorization")
        request.setValue("application/xml, text/vcard, */*;q=0.8", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
        }
        if let contentType {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if let depth {
            request.setValue(String(depth), forHTTPHeaderField: "Depth")
        }
        if let ifMatch {
            request.setValue(ifMatch, forHTTPHeaderField: "If-Match")
        }
        return request
    }

    /// Löst einen href aus einer multistatus-Antwort gegen die iCloud-Basis auf.
    static func resolve(_ href: String, against base: URL = baseURL) -> URL? {
        if let url = URL(string: href), url.scheme != nil {
            return url
        }
        return URL(string: href, relativeTo: base)?.absoluteURL
    }

    /// Stellt sicher, dass eine Collection-URL mit "/" endet.
    /// (URL.path streicht den trailing slash, deshalb absoluteString prüfen.)
    static func collectionURL(_ url: URL) -> URL {
        if url.absoluteString.hasSuffix("/") {
            return url
        }
        return URL(string: url.absoluteString + "/") ?? url
    }

    // MARK: - Discovery

    /// Baut die Discovery-Anfrage: PROPFIND Depth:0 auf die Server-Root — ohne HTTP, testbar.
    /// (Issue #7, v0.11.3: iCloud beantwortet GET /.well-known/carddav mit 400
    /// "Invalid resource URL" — current-user-principal steht in der PROPFIND-Antwort
    /// der Root. Lokal gegen contacts.icloud.com verifiziert.)
    func principalRequest() -> URLRequest {
        makeRequest(url: Self.baseURL, method: "PROPFIND", body: Self.propfindBody,
                    contentType: "application/xml; charset=utf-8", depth: 0)
    }

    /// PROPFIND (Depth:0) Root → principal-URL (aus D:current-user-principal).
    func discoverPrincipal() async throws -> URL {
        let (data, _) = try await perform(principalRequest())
        guard let parsed = try? CardDAVMultistatusParser.parse(data),
              let href = parsed.principalHref,
              let url = Self.resolve(href) else {
            throw CardDAVError.discoveryFailed("Kein current-user-principal in der Root-Antwort gefunden.")
        }
        return url
    }

    /// PROPFIND (Depth:0) principal → addressbook-home-set.
    func discoverHomeSet(principal: URL) async throws -> URL {
        let request = makeRequest(url: principal, method: "PROPFIND", body: Self.propfindBody,
                                  contentType: "application/xml; charset=utf-8", depth: 0)
        let (data, _) = try await perform(request)
        let parsed = try CardDAVMultistatusParser.parse(data)
        guard let href = parsed.homeSetHrefs.first, let url = Self.resolve(href) else {
            throw CardDAVError.discoveryFailed("Kein addressbook-home-set in der principal-Antwort gefunden.")
        }
        return url
    }

    /// PROPFIND (Depth:1) home-set → Addressbook-URL.
    func discoverAddressBook(homeSet: URL) async throws -> URL {
        let request = makeRequest(url: Self.collectionURL(homeSet), method: "PROPFIND", body: Self.propfindBody,
                                  contentType: "application/xml; charset=utf-8", depth: 1)
        let (data, _) = try await perform(request)
        let parsed = try CardDAVMultistatusParser.parse(data)
        guard let href = parsed.addressBookHrefs.first, let url = Self.resolve(href) else {
            throw CardDAVError.discoveryFailed("Kein Addressbook in der home-set-Antwort gefunden.")
        }
        return Self.collectionURL(url)
    }

    /// PROPFIND (Depth:1) addressbook → hrefs + etags der vCards; die vCard-Inhalte kommen
    /// danach per GET auf die jeweilige href (Issue #7, v0.11.3: iCloud liefert
    /// card:address-data in PROPFIND-Antworten NICHT — propstat 404; nur GET des .vcf
    /// liefert die vCard. Lokal gegen contacts.icloud.com verifiziert.)
    func fetchExistingContacts(addressBook: URL) async throws -> [ExistingContact] {
        let request = makeRequest(url: Self.collectionURL(addressBook), method: "PROPFIND", body: Self.propfindBody,
                                  contentType: "application/xml; charset=utf-8", depth: 1)
        let (data, _) = try await perform(request)
        let parsed = try CardDAVMultistatusParser.parse(data)
        var existing: [ExistingContact] = []
        for resource in parsed.contactResources {
            guard let url = Self.resolve(resource.href, against: addressBook) else { continue }
            let getRequest = makeRequest(url: url, method: "GET")
            guard let (vcardData, _) = try? await perform(getRequest),
                  let vcard = String(data: vcardData, encoding: .utf8),
                  let contact = try? VCardDecoder.decode(vcard) else { continue }
            existing.append(ExistingContact(contact: contact, href: resource.href, etag: resource.etag))
        }
        return existing
    }

    // MARK: - Upload

    /// Wohin würde der Kontakt geladen: neu anlegen oder bestehendes Duplikat aktualisieren.
    /// Wirft CardDAVError.duplicate NICHT — das Duplikat ist hier ein normales Ergebnis,
    /// das die UI als Merge-Vorschau zeigt (Spec §8 Punkt 6 / §9).
    func resolveUploadTarget(for contact: Contact) async throws -> UploadTarget {
        let principal = try await discoverPrincipal()
        let homeSet = try await discoverHomeSet(principal: principal)
        let addressBook = try await discoverAddressBook(homeSet: homeSet)
        let existing = try await fetchExistingContacts(addressBook: addressBook)

        if let match = DuplicateMatcher.findDuplicate(of: contact, in: existing) {
            return .duplicate(match: match)
        }
        return .new(addressBook: addressBook)
    }

    /// Baut die PUT-Anfrage für einen neuen Kontakt — ohne HTTP, testbar.
    /// Body = `VCardEncoder.encodeData` (UTF-8-Bytes der vCard, Issue #10),
    /// Content-Type deklariert `charset=utf-8` (vCard 4.0 ist UTF-8, RFC 6350 §3.3).
    func newContactRequest(contact: Contact, addressBook: URL) -> URLRequest {
        let fileName = contact.id.uuidString.uppercased() + ".vcf"
        let putURL = Self.collectionURL(addressBook).appendingPathComponent(fileName)
        return makeRequest(url: putURL, method: "PUT", body: VCardEncoder.encodeData(contact),
                           contentType: "text/vcard; charset=utf-8")
    }

    /// Legt den Kontakt als neue vCard an: PUT <uuid>.vcf auf das Addressbook.
    /// Rückgabe: href der neu angelegten vCard.
    func createNew(contact: Contact, addressBook: URL) async throws -> String {
        let request = newContactRequest(contact: contact, addressBook: addressBook)
        _ = try await perform(request)
        guard let url = request.url else {
            throw CardDAVError.invalidResponse
        }
        return url.absoluteString
    }

    /// Aktualisiert eine bestehende vCard: PUT auf die bestehende href mit
    /// Header If-Match: <etag> (optimistic locking), Body = gemergte vCard.
    /// Rückgabe: href der aktualisierten vCard.
    func updateExisting(href: String, etag: String, contact: Contact) async throws -> String {
        let request = try updateRequest(href: href, etag: etag, contact: contact)
        _ = try await perform(request)
        guard let url = request.url else {
            throw CardDAVError.invalidResponse
        }
        return url.absoluteString
    }

    /// Baut die PUT-Anfrage für ein Update (If-Match gegen etag) — ohne HTTP, testbar.
    func updateRequest(href: String, etag: String, contact: Contact) throws -> URLRequest {
        guard let url = Self.resolve(href) else {
            throw CardDAVError.discoveryFailed("Ungültiger href für Update: \(href)")
        }
        // Body = UTF-8-Bytes der vCard via VCardEncoder.encodeData, charset im Header (Issue #10).
        return makeRequest(url: url, method: "PUT", body: VCardEncoder.encodeData(contact),
                           contentType: "text/vcard; charset=utf-8", ifMatch: etag)
    }

    /// Lädt den Kontakt nach iCloud hoch. Wirft CardDAVError.duplicate,
    /// wenn ein Duplikat (E-Mail/Tel/Name+Firma) in iCloud existiert.
    /// Rückgabe: href des neu angelegten vCard.
    /// (UI-Flow mit Merge siehe resolveUploadTarget/createNew/updateExisting.)
    func upload(contact: Contact) async throws -> String {
        switch try await resolveUploadTarget(for: contact) {
        case .new(let addressBook):
            return try await createNew(contact: contact, addressBook: addressBook)
        case .duplicate(let match):
            throw CardDAVError.duplicate(match.contact)
        }
    }

    // MARK: - HTTP helpers

    /// Führt die Anfrage aus; Netzwerkfehler und HTTP 429/5xx werden mit Backoff
    /// wiederholt (Spec §11 Punkt 6), 4xx sofort als Fehler geworfen.
    /// Jeder Versuch wird per NSLog geloggt (Issue #7) — siehe logRequest/logResponse/logError.
    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try await Retry.perform {
            Self.logRequest(request)
            let (data, response) = try await data(for: request)
            guard let http = response as? HTTPURLResponse else {
                Self.logResponse(response, data: data)
                throw CardDAVError.invalidResponse
            }
            Self.logResponse(http, data: data)
            guard (200..<300).contains(http.statusCode) else {
                throw CardDAVError.httpStatus(http.statusCode, Self.bodyString(data))
            }
            return (data, http)
        }
    }

    private func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch {
            Self.logError(error)
            throw CardDAVError.network(error)
        }
    }

    private static func bodyString(_ data: Data) -> String {
        String(data: data, encoding: .utf8) ?? ""
    }

    // MARK: - Logging (Issue #7)

    /// Loggt ausgehende CardDAV-Requests per NSLog (sichtbar in Console.app) —
    /// NIEMALS den Authorization-Header loggen (Basic Auth mit Apple-ID + Passwort),
    /// nur Methode + URL.
    static func logRequest(_ request: URLRequest) {
        NSLog("[CardDAV] --> %@ %@", request.httpMethod ?? "?", request.url?.absoluteString ?? "?")
    }

    /// Loggt CardDAV-Antworten per NSLog wie die AI-Clients (v0.8.1): Status, finale
    /// URL und Body (auf `bodyLimit` Zeichen gekürzt — eine Depth:1-Antwort kann alle
    /// vCards enthalten). Enthält nie Zugangsdaten.
    static func logResponse(_ response: URLResponse, data: Data, bodyLimit: Int = 4000) {
        let body = Self.bodyString(data)
        let excerpt = body.count > bodyLimit
            ? String(body.prefix(bodyLimit)) + " … [\(body.count) Zeichen gesamt]"
            : body
        if let http = response as? HTTPURLResponse {
            NSLog("[CardDAV] <-- HTTP %d von %@, Body (%d Zeichen): %@",
                  http.statusCode, http.url?.absoluteString ?? "?", body.count, excerpt)
        } else {
            NSLog("[CardDAV] <-- Antwort ohne HTTP-Status, Body (%d Zeichen): %@", body.count, excerpt)
        }
    }

    /// Loggt Netzwerkfehler inkl. URLError-Code (z. B. -1012 = Zertifikat nicht vertraut).
    static func logError(_ error: Error) {
        if let urlError = error as? URLError {
            NSLog("[CardDAV] <-- URLError %d (%@): %@",
                  urlError.code.rawValue, String(describing: urlError.code), urlError.localizedDescription)
        } else {
            NSLog("[CardDAV] <-- Fehler: %@", error.localizedDescription)
        }
    }
}

/// Ziel des Uploads nach der Duplikat-Prüfung (Spec §8 Punkt 6).
enum UploadTarget {
    /// Kein Duplikat: neu anlegen via PUT <uuid>.vcf.
    case new(addressBook: URL)
    /// Duplikat gefunden: bestehende vCard (href + etag) aktualisieren via PUT mit If-Match.
    case duplicate(match: DuplicateMatch)
}

enum CardDAVError: Error, LocalizedError {
    case invalidResponse
    case httpStatus(Int, String)
    case discoveryFailed(String)
    case xml(String)
    case duplicate(Contact)
    case network(Error)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Ungültige Antwort vom iCloud-Server."
        case .httpStatus(let code, let body):
            switch code {
            case 401, 403:
                return "iCloud-Anmeldung fehlgeschlagen (Fehler \(code)) — bitte Apple-ID und app-spezifisches Passwort in den Einstellungen prüfen."
            case 429:
                return "iCloud-Server überlastet (429) — nach kurzem Warten wird automatisch erneut versucht."
            default:
                return "iCloud-Server meldet Fehler \(code): \(body)"
            }
        case .discoveryFailed(let detail):
            return "CardDAV-Discovery fehlgeschlagen: \(detail)"
        case .xml(let detail):
            return "CardDAV-XML konnte nicht geparst werden: \(detail)"
        case .duplicate(let contact):
            let name = "\(contact.firstName) \(contact.lastName)".trimmingCharacters(in: .whitespaces)
            return "Kontakt existiert bereits in iCloud: \(name.isEmpty ? "Unbekannt" : name)"
        case .network(let error):
            // Issue #7: bekannte URLError-Codes (Zertifikat -1012/-1200…, Timeout,
            // keine Internetverbindung) bekommen eine eigene fachliche Meldung.
            if let message = URLErrorCause.userMessage(for: error) {
                return message
            }
            return "Netzwerkfehler: \(error.localizedDescription)"
        }
    }
}
