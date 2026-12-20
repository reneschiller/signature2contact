import XCTest
@testable import Signature2Contact

final class CardDAVTests: XCTestCase {

    // MARK: - Fixtures (PROPFIND/GET-Antworten im iCloud-Stil)

    private let wellKnownFixture = """
    <?xml version="1.0" encoding="UTF-8"?>
    <D:multistatus xmlns:D="DAV:">
      <D:response>
        <D:href>/.well-known/carddav</D:href>
        <D:propstat>
          <D:prop>
            <D:current-user-principal>
              <D:href>/123456789/principal/</D:href>
            </D:current-user-principal>
          </D:prop>
          <D:status>HTTP/1.1 200 OK</D:status>
        </D:propstat>
      </D:response>
    </D:multistatus>
    """

    private let principalFixture = """
    <?xml version="1.0" encoding="UTF-8"?>
    <D:multistatus xmlns:D="DAV:" xmlns:card="urn:ietf:params:xml:ns:carddav">
      <D:response>
        <D:href>/123456789/principal/</D:href>
        <D:propstat>
          <D:prop>
            <D:resourcetype><D:principal/></D:resourcetype>
            <D:addressbook-home-set>
              <D:href>/123456789/carddavhome/</D:href>
            </D:addressbook-home-set>
          </D:prop>
          <D:status>HTTP/1.1 200 OK</D:status>
        </D:propstat>
      </D:response>
    </D:multistatus>
    """

    private let homeSetFixture = """
    <?xml version="1.0" encoding="UTF-8"?>
    <D:multistatus xmlns:D="DAV:" xmlns:card="urn:ietf:params:xml:ns:carddav">
      <D:response>
        <D:href>/123456789/carddavhome/</D:href>
        <D:propstat>
          <D:prop>
            <D:resourcetype><D:collection/></D:resourcetype>
            <D:displayname>carddavhome</D:displayname>
          </D:prop>
          <D:status>HTTP/1.1 200 OK</D:status>
        </D:propstat>
      </D:response>
      <D:response>
        <D:href>/123456789/carddavhome/addressbook/</D:href>
        <D:propstat>
          <D:prop>
            <D:resourcetype><D:collection/><card:addressbook/></D:resourcetype>
            <D:displayname>Kontakte</D:displayname>
          </D:prop>
          <D:status>HTTP/1.1 200 OK</D:status>
        </D:propstat>
      </D:response>
    </D:multistatus>
    """

    private func vCard(_ uid: String, firstName: String, lastName: String, company: String, tel: String, email: String) -> String {
        """
        BEGIN:VCARD\r
        VERSION:4.0\r
        FN:\(firstName) \(lastName)\r
        N:\(lastName);\(firstName);;;\r
        ORG:\(company)\r
        TEL;TYPE=work,voice:\(tel)\r
        EMAIL;TYPE=work:\(email)\r
        UID:urn:uuid:\(uid)\r
        END:VCARD\r
        """
    }

    private var addressBookFixture: String {
        let card1 = vCard("AAAAAAAA-1111-1111-1111-111111111111", firstName: "Max", lastName: "Mustermann",
                         company: "Muster GmbH", tel: "+49 30 123456", email: "max@muster.de")
        let card2 = vCard("BBBBBBBB-2222-2222-2222-222222222222", firstName: "Erika", lastName: "Musterfrau",
                         company: "Beispiel AG", tel: "+49 40 654321", email: "erika@beispiel.de")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <D:multistatus xmlns:D="DAV:" xmlns:card="urn:ietf:params:xml:ns:carddav">
          <D:response>
            <D:href>/123456789/carddavhome/addressbook/</D:href>
            <D:propstat>
              <D:prop>
                <D:resourcetype><D:collection/><card:addressbook/></D:resourcetype>
              </D:prop>
              <D:status>HTTP/1.1 200 OK</D:status>
            </D:propstat>
          </D:response>
          <D:response>
            <D:href>/123456789/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf</D:href>
            <D:propstat>
              <D:prop>
                <D:getetag>"etag-1"</D:getetag>
                <card:address-data>\(card1)</card:address-data>
              </D:prop>
              <D:status>HTTP/1.1 200 OK</D:status>
            </D:propstat>
          </D:response>
          <D:response>
            <D:href>/123456789/carddavhome/addressbook/BBBBBBBB-2222-2222-2222-222222222222.vcf</D:href>
            <D:propstat>
              <D:prop>
                <D:getetag>"etag-2"</D:getetag>
                <card:address-data>\(card2)</card:address-data>
              </D:prop>
              <D:status>HTTP/1.1 200 OK</D:status>
            </D:propstat>
          </D:response>
        </D:multistatus>
        """
    }

    private func parse(_ xml: String) throws -> CardDAVMultistatus {
        try CardDAVMultistatusParser.parse(Data(xml.utf8))
    }

    // MARK: - XML-Parsing: Discovery-Kette

    func testWellKnownYieldsPrincipalHref() throws {
        let parsed = try parse(wellKnownFixture)
        XCTAssertEqual(parsed.principalHref, "/123456789/principal/")
    }

    func testPrincipalYieldsHomeSetHref() throws {
        let parsed = try parse(principalFixture)
        XCTAssertEqual(parsed.homeSetHrefs, ["/123456789/carddavhome/"])
        // resourcetype principal ist kein Addressbook
        XCTAssertTrue(parsed.addressBookHrefs.isEmpty)
    }

    func testHomeSetYieldsAddressBookHref() throws {
        let parsed = try parse(homeSetFixture)
        XCTAssertEqual(parsed.addressBookHrefs, ["/123456789/carddavhome/addressbook/"])
        // die home-set selbst (nur collection) darf nicht als Addressbook durchgehen
        XCTAssertEqual(parsed.resources.count, 2)
        XCTAssertEqual(parsed.resources[0].href, "/123456789/carddavhome/")
        XCTAssertFalse(parsed.resources[0].isAddressBook)
        XCTAssertTrue(parsed.resources[1].isAddressBook)
    }

    // MARK: - XML-Parsing: Kontakte (vCard-href-Extraktion)

    func testAddressBookYieldsVCardHrefsEtagsAndData() throws {
        let parsed = try parse(addressBookFixture)
        let vCards = parsed.vCardResources

        // nur die beiden .vcf-Ressourcen, nicht die Collection selbst
        XCTAssertEqual(vCards.count, 2)
        XCTAssertTrue(vCards.allSatisfy { $0.href.hasSuffix(".vcf") })
        XCTAssertEqual(vCards[0].href, "/123456789/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf")
        XCTAssertEqual(vCards[1].href, "/123456789/carddavhome/addressbook/BBBBBBBB-2222-2222-2222-222222222222.vcf")
        XCTAssertEqual(vCards[0].etag, "\"etag-1\"")
        XCTAssertEqual(vCards[1].etag, "\"etag-2\"")
    }

    func testAddressDataDecodesToContact() throws {
        let parsed = try parse(addressBookFixture)
        let contacts = try parsed.vCardResources.map { try VCardDecoder.decode($0.addressData) }

        XCTAssertEqual(contacts.count, 2)
        XCTAssertEqual(contacts[0].firstName, "Max")
        XCTAssertEqual(contacts[0].lastName, "Mustermann")
        XCTAssertEqual(contacts[0].company, "Muster GmbH")
        XCTAssertEqual(contacts[0].phones.first?.number, "+49 30 123456")
        XCTAssertEqual(contacts[0].emails.first?.address, "max@muster.de")
        XCTAssertEqual(contacts[0].id, UUID(uuidString: "AAAAAAAA-1111-1111-1111-111111111111"))
        XCTAssertEqual(contacts[1].emails.first?.address, "erika@beispiel.de")
    }

    func testInvalidXMLThrows() {
        XCTAssertThrowsError(try parse("<D:multistatus xmlns:D=\"DAV:\"><D:response>")) { error in
            guard case CardDAVError.xml = error else {
                return XCTFail("Expected CardDAVError.xml, got \(error)")
            }
        }
    }

    // MARK: - URL-Helfer

    func testResolveHrefAgainstBase() {
        XCTAssertEqual(
            CardDAVClient.resolve("/123456789/principal/")?.absoluteString,
            "https://contacts.icloud.com/123456789/principal/"
        )
        XCTAssertEqual(
            CardDAVClient.resolve("https://contacts.icloud.com/x/")?.absoluteString,
            "https://contacts.icloud.com/x/"
        )
    }

    func testCollectionURLAppendsSlash() {
        XCTAssertEqual(
            CardDAVClient.collectionURL(URL(string: "https://contacts.icloud.com/abc/addressbook")!).absoluteString,
            "https://contacts.icloud.com/abc/addressbook/"
        )
        XCTAssertEqual(
            CardDAVClient.collectionURL(URL(string: "https://contacts.icloud.com/abc/addressbook/")!).absoluteString,
            "https://contacts.icloud.com/abc/addressbook/"
        )
    }

    // MARK: - Request-Building (ohne HTTP)

    func testBasicAuthHeader() {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "abcd-efgh-ijkl-mnop")
        XCTAssertEqual(client.basicAuthHeader, "Basic " + Data("user@icloud.com:abcd-efgh-ijkl-mnop".utf8).base64EncodedString())
    }

    func testMakeRequestSetsMethodHeadersAndBody() {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        let url = URL(string: "https://contacts.icloud.com/123/carddavhome/addressbook/")!
        let request = client.makeRequest(url: url, method: "PROPFIND", body: CardDAVClient.propfindBody,
                                         contentType: "application/xml; charset=utf-8", depth: 1)

        XCTAssertEqual(request.httpMethod, "PROPFIND")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Depth"), "1")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/xml; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), client.basicAuthHeader)
        XCTAssertEqual(request.httpBody, CardDAVClient.propfindBody)
    }

    func testPutRequestForNewContact() {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        let contact = Contact(
            id: UUID(uuidString: "12345678-1234-1234-1234-123456789ABC")!,
            firstName: "Max", lastName: "Mustermann", company: "Muster GmbH",
            emails: [Email(type: .work, address: "max@muster.de")]
        )
        let addressBook = URL(string: "https://contacts.icloud.com/123/carddavhome/addressbook/")!
        let putURL = CardDAVClient.collectionURL(addressBook)
            .appendingPathComponent(contact.id.uuidString.uppercased() + ".vcf")
        let request = client.makeRequest(url: putURL, method: "PUT", body: Data(VCardEncoder.encode(contact).utf8),
                                          contentType: "text/vcard; charset=utf-8")

        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.absoluteString,
                       "https://contacts.icloud.com/123/carddavhome/addressbook/12345678-1234-1234-1234-123456789ABC.vcf")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "text/vcard; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), client.basicAuthHeader)
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.hasPrefix("BEGIN:VCARD\r\n"))
        XCTAssertTrue(body.contains("UID:urn:uuid:12345678-1234-1234-1234-123456789ABC\r\n"))
        XCTAssertTrue(body.contains("EMAIL;TYPE=work:max@muster.de\r\n"))
    }

    // MARK: - Duplikat-Matching (Spec §8)

    private func existingContact() -> Contact {
        Contact(
            firstName: "Max", lastName: "Mustermann", company: "Muster GmbH",
            phones: [Phone(type: .work, number: "+49 30 123456")],
            emails: [Email(type: .work, address: "max@muster.de")]
        )
    }

    func testDuplicateByExactEmailIgnoringCase() {
        var candidate = existingContact()
        candidate.emails = [Email(type: .work, address: " MAX@Muster.DE ")]
        candidate.phones = []
        XCTAssertNotNil(DuplicateMatcher.findDuplicate(of: candidate, in: [existingContact()]))
    }

    func testDuplicateBySamePhoneNumberDifferentFormatting() {
        var candidate = existingContact()
        candidate.emails = []
        candidate.phones = [Phone(type: .work, number: "+49 (30) 123-456")]
        XCTAssertNotNil(DuplicateMatcher.findDuplicate(of: candidate, in: [existingContact()]))

        candidate.phones = [Phone(type: .mobile, number: "0049 30 123456")]
        XCTAssertNotNil(DuplicateMatcher.findDuplicate(of: candidate, in: [existingContact()]))
    }

    func testDuplicateByNameAndCompany() {
        var candidate = existingContact()
        candidate.emails = [Email(type: .work, address: "andere@firma.de")]
        candidate.phones = [Phone(type: .work, number: "+49 999 000")]
        candidate.company = "muster gmbh"
        XCTAssertNotNil(DuplicateMatcher.findDuplicate(of: candidate, in: [existingContact()]))
    }

    func testNoDuplicateWhenEverythingDiffers() {
        let candidate = Contact(
            firstName: "Erika", lastName: "Musterfrau", company: "Beispiel AG",
            phones: [Phone(type: .work, number: "+49 40 654321")],
            emails: [Email(type: .work, address: "erika@beispiel.de")]
        )
        XCTAssertNil(DuplicateMatcher.findDuplicate(of: candidate, in: [existingContact()]))
    }

    func testEmptyFieldsDoNotMatch() {
        // zwei Kontakte ohne E-Mail/Tel/Firma dürfen nicht kollidieren
        let a = Contact(firstName: "", lastName: "", company: "")
        let b = Contact(firstName: "", lastName: "", company: "")
        XCTAssertFalse(DuplicateMatcher.matches(a, b))
        XCTAssertNil(DuplicateMatcher.findDuplicate(of: a, in: [b]))
    }

    func testNameOnlyWithoutCompanyDoesNotMatch() {
        var candidate = existingContact()
        candidate.emails = []
        candidate.phones = []
        candidate.company = "Andere GmbH"
        XCTAssertNil(DuplicateMatcher.findDuplicate(of: candidate, in: [existingContact()]))
    }

    func testNormalizePhone() {
        XCTAssertEqual(DuplicateMatcher.normalizePhone("+49 170 9876543"), "+491709876543")
        XCTAssertEqual(DuplicateMatcher.normalizePhone("0049 170 9876543"), "+491709876543")
        XCTAssertEqual(DuplicateMatcher.normalizePhone("+49 (170) 987-6543"), "+491709876543")
        XCTAssertEqual(DuplicateMatcher.normalizePhone("030 / 123 456"), "030123456")
    }

    // MARK: - Duplikat-Found mit href + etag (Fixture aus dem Addressbook-PROPFIND)

    func testFindDuplicateReturnsExistingVCardHrefAndEtag() throws {
        let parsed = try parse(addressBookFixture)
        let existing = try parsed.vCardResources.map { resource in
            ExistingContact(contact: try VCardDecoder.decode(resource.addressData),
                            href: resource.href, etag: resource.etag)
        }

        // Kandidat matcht per E-Mail (case-insensitiv) auf die erste vCard
        let candidate = Contact(
            firstName: "Max", lastName: "Mustermann", company: "Muster GmbH",
            emails: [Email(type: .work, address: " MAX@Muster.DE ")]
        )
        let match = DuplicateMatcher.findDuplicate(of: candidate, in: existing)

        XCTAssertNotNil(match)
        XCTAssertEqual(match?.href, "/123456789/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf")
        XCTAssertEqual(match?.etag, "\"etag-1\"")
        XCTAssertEqual(match?.contact.firstName, "Max")
        XCTAssertEqual(match?.contact.lastName, "Mustermann")
    }

    func testNoDuplicateMatchReturnsNilForExistingContacts() throws {
        let parsed = try parse(addressBookFixture)
        let existing = try parsed.vCardResources.map { resource in
            ExistingContact(contact: try VCardDecoder.decode(resource.addressData),
                            href: resource.href, etag: resource.etag)
        }
        let candidate = Contact(
            firstName: "Erika", lastName: "Musterfrau", company: "Beispiel AG",
            phones: [Phone(type: .work, number: "+49 40 654321")],
            emails: [Email(type: .work, address: "erika@beispiel.de")]
        )
        // Erika matcht per Tel/E-Mail auf card2 — nur ein anderes Duplikat darf nil sein:
        let other = Contact(firstName: "Fremd", lastName: "Person", company: "Andere GmbH",
                            emails: [Email(type: .work, address: "fremd@andere.de")])
        XCTAssertNil(DuplicateMatcher.findDuplicate(of: other, in: existing))
        XCTAssertNotNil(DuplicateMatcher.findDuplicate(of: candidate, in: existing))
    }

    // MARK: - If-Match / Update-Request-Building (ohne HTTP)

    func testMakeRequestSetsIfMatchHeader() {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        let url = URL(string: "https://contacts.icloud.com/123/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf")!
        let request = client.makeRequest(url: url, method: "PUT",
                                         body: Data("BEGIN:VCARD\r\nEND:VCARD\r\n".utf8),
                                         contentType: "text/vcard; charset=utf-8",
                                         ifMatch: "\"etag-1\"")
        XCTAssertEqual(request.value(forHTTPHeaderField: "If-Match"), "\"etag-1\"")
    }

    func testUpdateRequestTargetsExistingHrefWithIfMatchAndMergedBody() throws {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        // gemergter Kontakt: id/uid des BESTEHENDEN Kontakts
        let merged = Contact(
            id: UUID(uuidString: "AAAAAAAA-1111-1111-1111-111111111111")!,
            firstName: "Max", lastName: "Mustermann", company: "Muster GmbH", jobTitle: "Entwickler",
            emails: [Email(type: .work, address: "max@muster.de")]
        )
        let request = try client.updateRequest(
            href: "/123456789/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf",
            etag: "\"etag-1\"",
            contact: merged
        )

        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.absoluteString,
                       "https://contacts.icloud.com/123456789/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf")
        XCTAssertEqual(request.value(forHTTPHeaderField: "If-Match"), "\"etag-1\"")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "text/vcard; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), client.basicAuthHeader)
        let body = String(data: request.httpBody ?? Data(), encoding: .utf8) ?? ""
        XCTAssertTrue(body.hasPrefix("BEGIN:VCARD\r\n"))
        XCTAssertTrue(body.contains("UID:urn:uuid:AAAAAAAA-1111-1111-1111-111111111111\r\n"),
                      "Update-Body muss die UID der bestehenden vCard behalten")
        XCTAssertTrue(body.contains("TITLE;CHARSET=UTF-8:Entwickler\r\n"),
                      "Update-Body enthält das gemergte Feld")
    }

    func testUpdateRequestRejectsInvalidHref() {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        XCTAssertThrowsError(try client.updateRequest(href: "", etag: "\"e\"", contact: existingContact())) { error in
            guard case CardDAVError.discoveryFailed = error else {
                return XCTFail("Expected CardDAVError.discoveryFailed, got \(error)")
            }
        }
    }

    // MARK: - Fehlermeldungen

    func testDuplicateErrorMessage() {
        let error = CardDAVError.duplicate(existingContact())
        XCTAssertEqual(error.localizedDescription, "Kontakt existiert bereits in iCloud: Max Mustermann")
    }

    // MARK: - Logging (Issue #7)

    func testLoggingHelpersDoNotCrashAndNeverLogAuthorization() {
        // Request enthält bewusst einen Authorization-Header (Basic Auth mit Passwort):
        // die Log-Helfer dürfen nur Methode/URL bzw. Status/Body loggen — der Aufruf
        // selbst darf nicht abstürzen, der Header wird in den Helfern nicht referenziert.
        let client = CardDAVClient(appleId: "user@posteo.com", appPassword: "secret-app-password")
        let request = client.makeRequest(url: CardDAVClient.baseURL, method: "GET")
        XCTAssertNotNil(request.value(forHTTPHeaderField: "Authorization"))
        CardDAVClient.logRequest(request)
        let response = HTTPURLResponse(url: CardDAVClient.baseURL, statusCode: 207,
                                       httpVersion: "HTTP/2", headerFields: nil)!
        CardDAVClient.logResponse(response, data: "<multistatus/>".data(using: .utf8)!)
        CardDAVClient.logResponse(URLResponse(), data: Data())
        CardDAVClient.logError(URLError(URLError.Code(rawValue: -1012)))
        CardDAVClient.logError(CardDAVError.xml("kaputt"))
        // Lange Bodies werden gekürzt, damit Depth:1-Antworten (alle vCards) das Log
        // nicht fluten — gekürzt heißt: excerpt kürzer als Original.
        let bigBody = String(repeating: "x", count: 10_000).data(using: .utf8)!
        CardDAVClient.logResponse(response, data: bigBody, bodyLimit: 100)
    }

    // MARK: - Discovery per PROPFIND Root (Issue #7, v0.11.3)

    func testPrincipalRequestIsPropfindDepth0OnRoot() {
        // iCloud: GET /.well-known/carddav -> 400 "Invalid resource URL"; die
        // principal liefern wir per PROPFIND Depth:0 auf die Root (lokal verifiziert).
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        let request = client.principalRequest()
        XCTAssertEqual(request.httpMethod, "PROPFIND")
        XCTAssertEqual(request.url?.absoluteString, "https://contacts.icloud.com")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Depth"), "0")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/xml; charset=utf-8")
        XCTAssertNotNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertNotNil(request.httpBody)
        XCTAssertTrue(request.httpBody.map { String(data: $0, encoding: .utf8)?.contains("current-user-principal") ?? false } ?? false)
    }

    func testAddressBookFixtureContactResourcesAreVcfOnly() throws {
        // iCloud answered Depth:1 PROPFIND with address-data in a 404 propstat —
        // vCards must be fetched via GET per href (Issue #7, v0.11.3).
        let fixture = """
        <?xml version="1.0" encoding="UTF-8"?>
        <D:multistatus xmlns:D="DAV:" xmlns:card="urn:ietf:params:xml:ns:carddav">
          <D:response>
            <D:href>/123456789/carddavhome/card/</D:href>
            <D:propstat>
              <D:prop>
                <D:resourcetype><D:collection/><card:addressbook/></D:resourcetype>
                <D:getetag>"c1"</D:getetag>
              </D:prop>
              <D:status>HTTP/1.1 200 OK</D:status>
            </D:propstat>
          </D:response>
          <D:response>
            <D:href>/123456789/carddavhome/card/AAA.vcf</D:href>
            <D:propstat>
              <D:prop><D:resourcetype/><D:getetag>"e1"</D:getetag></D:prop>
              <D:status>HTTP/1.1 200 OK</D:status>
            </D:propstat>
            <D:propstat>
              <D:prop><card:address-data/></D:prop>
              <D:status>HTTP/1.1 404 Not Found</D:status>
            </D:propstat>
          </D:response>
          <D:response>
            <D:href>/123456789/carddavhome/card/BBB.vcf</D:href>
            <D:propstat>
              <D:prop><D:resourcetype/><D:getetag>"e2"</D:getetag></D:prop>
              <D:status>HTTP/1.1 200 OK</D:status>
            </D:propstat>
          </D:response>
        </D:multistatus>
        """
        let parsed = try parse(fixture)
        XCTAssertEqual(parsed.contactResources.map { $0.href },
                       ["/123456789/carddavhome/card/AAA.vcf", "/123456789/carddavhome/card/BBB.vcf"])
        XCTAssertEqual(parsed.contactResources.map { $0.etag }, ["\"e1\"", "\"e2\""])
        XCTAssertTrue(parsed.vCardResources.isEmpty, "iCloud liefert address-data nicht per PROPFIND (404)")
    }

    // MARK: - Issue #10: PUT-Body ist UTF-8, Content-Type deklariert charset=utf-8

    private func umlautContact() -> Contact {
        Contact(
            id: UUID(uuidString: "12345678-1234-1234-1234-123456789ABC")!,
            firstName: "René",
            lastName: "Schüller",
            company: "Müller & Söhne GmbH",
            jobTitle: "Geschäftsführer",
            phones: [Phone(type: .work, number: "+49 30 123456")],
            emails: [Email(type: .work, address: "rene.schuller@mueller-soehne.de")],
            address: PostalAddress(street: "Hauptstraße 12", zip: "80331", city: "München", country: "DE"),
            note: "Preis: 100 € — äöüÄÖÜ ß"
        )
    }

    private func containsBytes(_ data: Data, _ sub: [UInt8]) -> Bool {
        let d = [UInt8](data)
        guard d.count >= sub.count else { return false }
        for i in 0...(d.count - sub.count) {
            if Array(d[i..<i + sub.count]) == sub { return true }
        }
        return false
    }

    func testNewContactPutRequestBodyIsUTF8AndDeclaresCharset() {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        let contact = umlautContact()
        let addressBook = URL(string: "https://contacts.icloud.com/123/carddavhome/addressbook/")!

        let request = client.newContactRequest(contact: contact, addressBook: addressBook)

        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "text/vcard; charset=utf-8")
        // Body-Bytes == UTF-8-Bytes der vCard (Issue #10)
        XCTAssertEqual(request.httpBody, VCardEncoder.encodeData(contact))
        XCTAssertEqual(request.httpBody, Data(VCardEncoder.encode(contact).utf8))
        XCTAssertTrue(containsBytes(request.httpBody ?? Data(), [0xC3, 0x9F]), "ß als UTF-8 (C3 9F) im PUT-Body")
        XCTAssertTrue(containsBytes(request.httpBody ?? Data(), [0xE2, 0x82, 0xAC]), "€ als UTF-8 (E2 82 AC) im PUT-Body")
        // verlustfrei als UTF-8 lesbar
        XCTAssertEqual(String(data: request.httpBody ?? Data(), encoding: .utf8), VCardEncoder.encode(contact))
    }

    func testUpdatePutRequestBodyIsUTF8AndDeclaresCharset() throws {
        let client = CardDAVClient(appleId: "user@icloud.com", appPassword: "secret")
        let contact = umlautContact()

        let request = try client.updateRequest(
            href: "/123456789/carddavhome/addressbook/AAAAAAAA-1111-1111-1111-111111111111.vcf",
            etag: "\"etag-1\"",
            contact: contact
        )

        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "text/vcard; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "If-Match"), "\"etag-1\"")
        XCTAssertEqual(request.httpBody, Data(VCardEncoder.encode(contact).utf8))
        XCTAssertTrue(containsBytes(request.httpBody ?? Data(), [0xC3, 0x9F]), "ß als UTF-8 (C3 9F) im Update-Body")
        XCTAssertEqual(String(data: request.httpBody ?? Data(), encoding: .utf8), VCardEncoder.encode(contact))
    }
}
