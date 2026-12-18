import XCTest
@testable import Signature2Contact

final class ContactTests: XCTestCase {
    func testCodableRoundTrip() throws {
        let contact = Contact(
            firstName: "Max",
            lastName: "Mustermann",
            company: "Muster GmbH",
            jobTitle: "Entwickler",
            phones: [Phone(type: .work, number: "+49 30 123456")],
            emails: [Email(type: .work, address: "max@muster.de")],
            address: PostalAddress(street: "Musterstraße 1", zip: "10115", city: "Berlin", country: "DE"),
            website: "https://muster.de",
            note: "",
            sourceSignature: "Max Mustermann\nMuster GmbH"
        )
        let data = try JSONEncoder().encode(contact)
        let decoded = try JSONDecoder().decode(Contact.self, from: data)
        XCTAssertEqual(decoded, contact)
    }

    func testEmptyContactEncodes() throws {
        let contact = Contact()
        let data = try JSONEncoder().encode(contact)
        let decoded = try JSONDecoder().decode(Contact.self, from: data)
        XCTAssertEqual(decoded, contact)
    }
}
