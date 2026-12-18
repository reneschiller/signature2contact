import XCTest
@testable import Signature2Contact

final class AIParserTests: XCTestCase {
    func testMistralResponseDecodingAndMapping() throws {
        let json = #"{"choices":[{"message":{"content":"{\"firstName\":\"Max\",\"lastName\":\"Mustermann\",\"company\":\"Muster GmbH\",\"jobTitle\":\"Entwickler\",\"phones\":[{\"type\":\"geschäftlich\",\"number\":\"+49 30 123456\"},{\"type\":\"mobil\",\"number\":\"+49 170 9876543\"}],\"emails\":[{\"type\":\"geschäftlich\",\"address\":\"max@muster.de\"}],\"address\":{\"street\":\"Musterstraße 1\",\"zip\":\"10115\",\"city\":\"Berlin\",\"country\":\"DE\"},\"website\":\"https://muster.de\",\"note\":\"\"}"}}]}"#
        let data = Data(json.utf8)

        let response = try JSONDecoder().decode(MistralResponse.self, from: data)
        let responseContent = try XCTUnwrap(response.choices.first?.message.content)

        let parsed = try JSONDecoder().decode(ParsedContact.self, from: Data(responseContent.utf8))
        let contact = parsed.toContact(sourceSignature: "Signaturtext")

        XCTAssertEqual(contact.firstName, "Max")
        XCTAssertEqual(contact.lastName, "Mustermann")
        XCTAssertEqual(contact.company, "Muster GmbH")
        XCTAssertEqual(contact.phones.count, 2)
        XCTAssertEqual(contact.phones[0].type, .work)
        XCTAssertEqual(contact.phones[1].type, .mobile)
        XCTAssertEqual(contact.emails.first?.address, "max@muster.de")
        XCTAssertEqual(contact.address.city, "Berlin")
        XCTAssertEqual(contact.sourceSignature, "Signaturtext")
    }

    func testContactSchemaIsValidJSON() {
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: MistralClient.contactSchema))
    }
}
