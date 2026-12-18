import XCTest
@testable import Signature2Contact

final class MergeTests: XCTestCase {

    private func existingContact() -> Contact {
        Contact(
            id: UUID(uuidString: "AAAAAAAA-1111-1111-1111-111111111111")!,
            firstName: "Max",
            lastName: "Mustermann",
            company: "Muster GmbH",
            jobTitle: "", // leer -> Default: übernehmen
            phones: [Phone(type: .work, number: "+49 30 123456")],
            emails: [Email(type: .work, address: "max@muster.de")],
            website: "https://alt.de", // gefüllt -> Default: behalten
            note: ""
        )
    }

    private func incomingContact() -> Contact {
        Contact(
            id: UUID(uuidString: "BBBBBBBB-2222-2222-2222-222222222222")!,
            firstName: "Max",
            lastName: "Mustermann",
            company: "Muster AG",
            jobTitle: "Entwickler",
            phones: [
                Phone(type: .work, number: "+49 30 123456"),       // Duplikat -> nicht übernehmen
                Phone(type: .mobile, number: "+49 170 9876543")     // neu -> übernehmen
            ],
            emails: [
                Email(type: .work, address: "max@muster.de"),        // Duplikat -> nicht übernehmen
                Email(type: .privateEmail, address: "max@privat.de") // neu -> übernehmen
            ],
            address: PostalAddress(street: "Musterstraße 1", zip: "10115", city: "Berlin", country: "DE"),
            website: "https://neu.de",
            note: "Neu aus Signatur"
        )
    }

    // MARK: - Default-Regel (Spec §9): leer -> übernehmen, gefüllt -> behalten

    func testDefaultApproveWhenExistingFieldIsEmpty() {
        let rows = ContactMerger.makeRows(existing: existingContact(), incoming: incomingContact())

        XCTAssertEqual(rows.first { $0.id == "jobTitle" }?.approved, true)
        XCTAssertEqual(rows.first { $0.id == "note" }?.approved, true)
        XCTAssertEqual(rows.first { $0.id == "address.street" }?.approved, true)
        XCTAssertEqual(rows.first { $0.id == "address.city" }?.approved, true)
    }

    func testDefaultDenyWhenExistingFieldIsFilled() {
        let rows = ContactMerger.makeRows(existing: existingContact(), incoming: incomingContact())

        XCTAssertEqual(rows.first { $0.id == "firstName" }?.approved, false)
        XCTAssertEqual(rows.first { $0.id == "company" }?.approved, false)
        XCTAssertEqual(rows.first { $0.id == "website" }?.approved, false)
    }

    func testDefaultDenyForPhoneAndEmailAlreadyExisting() {
        let rows = ContactMerger.makeRows(existing: existingContact(), incoming: incomingContact())

        XCTAssertEqual(rows.first { $0.id == "phone:+4930123456" }?.approved, false)
        XCTAssertEqual(rows.first { $0.id == "email:max@muster.de" }?.approved, false)
        XCTAssertEqual(rows.first { $0.id == "phone:+491709876543" }?.approved, true)
        XCTAssertEqual(rows.first { $0.id == "email:max@privat.de" }?.approved, true)
    }

    // MARK: - Merge-Ergebnis

    func testMergeAppliesDefaultDecisions() {
        let existing = existingContact()
        let incoming = incomingContact()
        let rows = ContactMerger.makeRows(existing: existing, incoming: incoming)

        let merged = ContactMerger.merge(existing: existing, incoming: incoming, rows: rows)

        XCTAssertEqual(merged.jobTitle, "Entwickler")        // leer -> übernommen
        XCTAssertEqual(merged.address.city, "Berlin")
        XCTAssertEqual(merged.company, "Muster GmbH")          // gefüllt -> bestehend behalten
        XCTAssertEqual(merged.website, "https://alt.de")
        XCTAssertEqual(merged.phones.count, 2)               // neuer Mobil-Eintrag ergänzt
        XCTAssertTrue(merged.phones.contains { $0.type == .mobile && $0.number == "+49 170 9876543" })
        XCTAssertEqual(merged.phones.filter { DuplicateMatcher.normalizePhone($0.number) == "+4930123456" }.count, 1,
                       "bestehende Nummer darf nicht dupliziert werden")
        XCTAssertEqual(merged.emails.count, 2)
        XCTAssertTrue(merged.emails.contains { $0.address == "max@privat.de" })
        XCTAssertEqual(merged.emails.filter { DuplicateMatcher.normalizeEmail($0.address) == "max@muster.de" }.count, 1)
    }

    func testMergedContactKeepsExistingIdentity() {
        let existing = existingContact()
        let incoming = incomingContact()
        let rows = ContactMerger.makeRows(existing: existing, incoming: incoming)

        let merged = ContactMerger.merge(existing: existing, incoming: incoming, rows: rows)

        XCTAssertEqual(merged.id, existing.id)
        let vCard = VCardEncoder.encode(merged)
        XCTAssertTrue(vCard.contains("UID:urn:uuid:AAAAAAAA-1111-1111-1111-111111111111\r\n"),
                      "gemergte vCard muss die UID des bestehenden Kontakts behalten")
    }

    // MARK: - Explizite Entscheidungen

    private func setApproved(_ id: String, _ approved: Bool, in rows: inout [MergeRow]) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else {
            return XCTFail("Merge-Zeile \(id) fehlt")
        }
        rows[index].approved = approved
    }

    func testExplicitDenyKeepsExistingValue() {
        var rows = ContactMerger.makeRows(existing: existingContact(), incoming: incomingContact())
        // jobTitle ist leer -> default approve; explizit deny -> bleibt leer
        setApproved("jobTitle", false, in: &rows)
        setApproved("phone:+491709876543", false, in: &rows)

        let merged = ContactMerger.merge(existing: existingContact(), incoming: incomingContact(), rows: rows)

        XCTAssertEqual(merged.jobTitle, "")
        XCTAssertEqual(merged.phones.count, 1, "deny: neue Nummer darf nicht ergänzt werden")
    }

    func testExplicitApproveOverwritesExistingValue() {
        var rows = ContactMerger.makeRows(existing: existingContact(), incoming: incomingContact())
        // company ist gefüllt -> default deny; explizit approve -> neuer Wert gewinnt
        setApproved("company", true, in: &rows)

        let merged = ContactMerger.merge(existing: existingContact(), incoming: incomingContact(), rows: rows)

        XCTAssertEqual(merged.company, "Muster AG")
    }

    func testExplicitApproveOfAlreadyExistingPhoneDoesNotDuplicate() {
        var rows = ContactMerger.makeRows(existing: existingContact(), incoming: incomingContact())
        setApproved("phone:+4930123456", true, in: &rows)

        let merged = ContactMerger.merge(existing: existingContact(), incoming: incomingContact(), rows: rows)

        XCTAssertEqual(merged.phones.filter { DuplicateMatcher.normalizePhone($0.number) == "+4930123456" }.count, 1)
    }
}
