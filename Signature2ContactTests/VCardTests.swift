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
        XCTAssertTrue(vCard.contains("ORG:Muster\\, GmbH\\; Export\\nZweig\r\n"))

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

        XCTAssertTrue(vCard.contains("FN:Max Mustermann\r\n"))
        XCTAssertTrue(vCard.contains("N:Mustermann;Max;;;\r\n"))
        XCTAssertTrue(vCard.contains("TEL;TYPE=work,voice:+49 30 123456\r\n"))
        XCTAssertTrue(vCard.contains("TEL;TYPE=cell,voice:+49 170 9876543\r\n"))
        XCTAssertTrue(vCard.contains("EMAIL;TYPE=work:max@muster.de\r\n"))
        XCTAssertTrue(vCard.contains("EMAIL;TYPE=home:max@privat.de\r\n"))
        XCTAssertTrue(vCard.contains("ADR;TYPE=work:;;Musterstraße 1;Berlin;;10115;DE\r\n"))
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
}
