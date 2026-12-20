import XCTest
@testable import Signature2Contact

final class VCardTests: XCTestCase {
    private func sampleContact() -> Contact {
        Contact(
            id: UUID(uuidString: "12345678-1234-1234-1234-123456789ABC")!,
            firstName: "Max",
            lastName: "Mustermann",
            company: "Muster GmbH",
            jobTitle: "Entwickler",
            phones: [
                Phone(type: .work, number: "+49 30 123456"),
                Phone(type: .mobile, number: "+49 170 9876543")
            ],
            emails: [
                Email(type: .work, address: "max@muster.de"),
                Email(type: .privateEmail, address: "max@privat.de")
            ],
            address: PostalAddress(street: "Musterstraße 1", zip: "10115", city: "Berlin", country: "DE"),
            website: "https://muster.de",
            note: "Notiz mit\nzweiter Zeile",
            sourceSignature: "Max Mustermann\nMuster GmbH"
        )
    }

    func testRoundTripPreservesCoreFields() throws {
        let contact = sampleContact()
        let vCard = VCardEncoder.encode(contact)
        let decoded = try VCardDecoder.decode(vCard)

        XCTAssertEqual(decoded.id, contact.id)
        XCTAssertEqual(decoded.firstName, contact.firstName)
        XCTAssertEqual(decoded.lastName, contact.lastName)
        XCTAssertEqual(decoded.company, contact.company)
        XCTAssertEqual(decoded.jobTitle, contact.jobTitle)
        XCTAssertEqual(decoded.phones, contact.phones)
        XCTAssertEqual(decoded.emails, contact.emails)
        XCTAssertEqual(decoded.address, contact.address)
        XCTAssertEqual(decoded.website, contact.website)
        XCTAssertEqual(decoded.note, contact.note)
    }

    func testEscapingOfCommaSemicolonAndNewline() throws {
        var contact = sampleContact()
        contact.company = "Muster, GmbH; Export\nZweig"

        let vCard = VCardEncoder.encode(contact)
        XCTAssertTrue(vCard.contains("ORG;CHARSET=UTF-8:Muster\\, GmbH\\; Export\\nZweig\r\n"))

        let decoded = try VCardDecoder.decode(vCard)
        XCTAssertEqual(decoded.company, "Muster, GmbH; Export\nZweig")
    }

    func testVersionAndCrlfLineEndings() {
        let vCard = VCardEncoder.encode(sampleContact())

        XCTAssertTrue(vCard.hasPrefix("BEGIN:VCARD\r\n"))
        XCTAssertTrue(vCard.contains("VERSION:4.0\r\n"))
        XCTAssertTrue(vCard.hasSuffix("END:VCARD\r\n"))

        let withoutCRLF = vCard.replacingOccurrences(of: "\r\n", with: "")
        XCTAssertFalse(withoutCRLF.contains("\r"), "Found a bare CR outside CRLF")
        XCTAssertFalse(withoutCRLF.contains("\n"), "Found a bare LF outside CRLF")
    }

    func testStructuredFieldsInOutput() {
        let vCard = VCardEncoder.encode(sampleContact())

        XCTAssertTrue(vCard.contains("FN;CHARSET=UTF-8:Max Mustermann\r\n"))
        XCTAssertTrue(vCard.contains("N;CHARSET=UTF-8:Mustermann;Max;;;\r\n"))
        XCTAssertTrue(vCard.contains("TEL;TYPE=work,voice:+49 30 123456\r\n"))
        XCTAssertTrue(vCard.contains("TEL;TYPE=cell,voice:+49 170 9876543\r\n"))
        XCTAssertTrue(vCard.contains("EMAIL;TYPE=work:max@muster.de\r\n"))
        XCTAssertTrue(vCard.contains("EMAIL;TYPE=home:max@privat.de\r\n"))
        XCTAssertTrue(vCard.contains("ADR;TYPE=work;CHARSET=UTF-8:;;Musterstraße 1;Berlin;;10115;DE\r\n"))
        XCTAssertTrue(vCard.contains("URL:https://muster.de\r\n"))
        XCTAssertTrue(vCard.contains("UID:urn:uuid:12345678-1234-1234-1234-123456789ABC\r\n"))
        XCTAssertTrue(vCard.contains("REV:"))
    }

    func testSuggestedFileName() {
        var contact = sampleContact()
        XCTAssertEqual(VCardFileWriter.suggestedFileName(for: contact), "Mustermann_Max.vcf")

        contact.lastName = ""
        XCTAssertEqual(VCardFileWriter.suggestedFileName(for: contact), "Max.vcf")

        contact.firstName = ""
        XCTAssertEqual(VCardFileWriter.suggestedFileName(for: contact), "Kontakt.vcf")

        contact.lastName = "Schiller/Rene:"
        contact.firstName = "René"
        XCTAssertEqual(VCardFileWriter.suggestedFileName(for: contact), "Schiller-Rene-_René.vcf")
    }

    // MARK: - Issue #10: Umlaute/Sonderzeichen als UTF-8 auf den Exportpfaden

    /// Fixture-Kontakt mit Umlauten, ß und € (Issue #10: "Straße" -> "Stra√üe").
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
            website: "https://müller-söhne.de",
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

    func testUmlautsEncodeAsValidUTF8Bytes() {
        let contact = umlautContact()
        let vCard = VCardEncoder.encode(contact)
        let data = VCardEncoder.encodeData(contact)

        // encodeData == Data(vCard.utf8) und verlustfrei als UTF-8 dekodierbar
        XCTAssertEqual(data, Data(vCard.utf8))
        XCTAssertEqual(String(data: data, encoding: .utf8), vCard)

        // UTF-8-Bytefolgen: ß = C3 9F, ä = C3 A4, ü = C3 BC, € = E2 82 AC
        XCTAssertTrue(containsBytes(data, [0xC3, 0x9F]), "ß muss als UTF-8 (C3 9F) kodiert sein")
        XCTAssertTrue(containsBytes(data, [0xC3, 0xA4]), "ä muss als UTF-8 (C3 A4) kodiert sein")
        XCTAssertTrue(containsBytes(data, [0xC3, 0xBC]), "ü muss als UTF-8 (C3 BC) kodiert sein")
        XCTAssertTrue(containsBytes(data, [0xE2, 0x82, 0xAC]), "€ muss als UTF-8 (E2 82 AC) kodiert sein")

        // Bug-Muster (Issue #10): UTF-8-Bytes als MacRoman gelesen -> "Stra√üe".
        // Das darf bei korrekter Kodierung NICHT der Originaltext sein:
        let asMacRoman = String(data: data, encoding: .macOSRoman)
        XCTAssertNotNil(asMacRoman)
        XCTAssertNotEqual(asMacRoman, vCard)
        XCTAssertTrue(asMacRoman?.contains("√") ?? false, "Kontrolle: MacRoman-Dekodierung zeigt das Mojibake-Muster √")

        // TEXT-Werte tragen CHARSET=UTF-8, damit Apples vCard-Parser (iPhone Kontakte)
        // sie als UTF-8 liest statt als MacRoman (Issue #10, live gegen iCloud verifiziert)
        XCTAssertTrue(vCard.contains("FN;CHARSET=UTF-8:"))
        XCTAssertTrue(vCard.contains("N;CHARSET=UTF-8:"))
        XCTAssertTrue(vCard.contains("ADR;TYPE=work;CHARSET=UTF-8:"))
        XCTAssertTrue(vCard.contains("NOTE;CHARSET=UTF-8:"))
    }

    func testDecoderIgnoresCharsetParams() throws {
        // so liegt die vCard in iCloud (CHARSET-Parameter an TEXT-Werten, Issue #10)
        let stored = """
        BEGIN:VCARD\r
        VERSION:4.0\r
        FN;CHARSET=UTF-8:Max Maier\r
        N;CHARSET=UTF-8:Maier;Max;;;\r
        ORG;CHARSET=UTF-8:Müller & Söhne GmbH\r
        TITLE;CHARSET=UTF-8:Geschäftsführer\r
        EMAIL;TYPE=work:max.maier@testtest.com\r
        ADR;TYPE=work;CHARSET=UTF-8:;;Maierstraße 45;Maierhausen;;12355;Germany\r
        NOTE;CHARSET=UTF-8:Preis: 100 €\r
        UID:urn:uuid:26286542-5B1D-410A-8C56-E0B25B8A3392\r
        END:VCARD\r
        """
        let decoded = try VCardDecoder.decode(stored)
        XCTAssertEqual(decoded.firstName, "Max")
        XCTAssertEqual(decoded.lastName, "Maier")
        XCTAssertEqual(decoded.company, "Müller & Söhne GmbH")
        XCTAssertEqual(decoded.jobTitle, "Geschäftsführer")
        XCTAssertEqual(decoded.address.street, "Maierstraße 45")
        XCTAssertEqual(decoded.address.city, "Maierhausen")
        XCTAssertEqual(decoded.note, "Preis: 100 €")
        XCTAssertEqual(decoded.emails.first?.address, "max.maier@testtest.com")
    }

    func testUmlautRoundTripPreservesAllFields() throws {
        let contact = umlautContact()
        let decoded = try VCardDecoder.decode(VCardEncoder.encode(contact))

        XCTAssertEqual(decoded, contact)
        XCTAssertEqual(decoded.firstName, "René")
        XCTAssertEqual(decoded.lastName, "Schüller")
        XCTAssertEqual(decoded.company, "Müller & Söhne GmbH")
        XCTAssertEqual(decoded.jobTitle, "Geschäftsführer")
        XCTAssertEqual(decoded.address.street, "Hauptstraße 12")
        XCTAssertEqual(decoded.address.city, "München")
        XCTAssertEqual(decoded.note, "Preis: 100 € — äöüÄÖÜ ß")
    }

    func testDecoderStripsUTF8BOM() throws {
        let contact = umlautContact()
        let bommed = "\u{FEFF}" + VCardEncoder.encode(contact)
        let decoded = try VCardDecoder.decode(bommed)
        XCTAssertEqual(decoded.address.street, "Hauptstraße 12")
        XCTAssertEqual(decoded.note, "Preis: 100 € — äöüÄÖÜ ß")
    }

    func testFileWriterWritesUTF8WithBOM() throws {
        let contact = umlautContact()
        let vCard = VCardEncoder.encode(contact)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("vcard-utf8-test-\(UUID().uuidString).vcf")
        defer { try? FileManager.default.removeItem(at: url) }

        try VCardFileWriter.write(vCard: vCard, to: url)

        let data = try Data(contentsOf: url)
        // Datei beginnt mit UTF-8-BOM und ist sonst exakt die UTF-8-Kodierung der vCard
        XCTAssertTrue(data.prefix(VCardFileWriter.utf8BOM.count) == VCardFileWriter.utf8BOM,
                      ".vcf muss mit UTF-8-BOM beginnen (Issue #10)")
        XCTAssertEqual(Data(data.dropFirst(VCardFileWriter.utf8BOM.count)), Data(vCard.utf8))
        XCTAssertTrue(containsBytes(data, [0xC3, 0x9F]), "ß als UTF-8 in der Datei")

        // Roundtrip über die geschriebene Datei (BOM wird vom Decoder gestrippt)
        let readBack = String(decoding: data, as: UTF8.self)
        let decoded = try VCardDecoder.decode(readBack)
        XCTAssertEqual(decoded, contact)
        XCTAssertEqual(decoded.address.street, "Hauptstraße 12")
    }
}
