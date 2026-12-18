import XCTest
@testable import Signature2Contact

final class AIParserTests: XCTestCase {
    func testMistralResponseDecodingAndMapping() throws {
        let json = #"{"choices":[{"message":{"content":"{\"firstName\":\"Max\",\"lastName\":\"Mustermann\",\"company\":\"Muster GmbH\",\"jobTitle\":\"Entwickler\",\"phones\":[{\"id\":\"44444444-4444-4444-4444-444444444444\",\"type\":\"geschäftlich\",\"number\":\"+49 30 123456\"},{\"id\":\"55555555-5555-5555-5555-555555555555\",\"type\":\"mobil\",\"number\":\"+49 170 9876543\"}],\"emails\":[{\"id\":\"66666666-6666-6666-6666-666666666666\",\"type\":\"geschäftlich\",\"address\":\"max@muster.de\"}],\"address\":{\"street\":\"Musterstraße 1\",\"zip\":\"10115\",\"city\":\"Berlin\",\"country\":\"DE\"},\"website\":\"https://muster.de\",\"note\":\"\"}"}}]}"#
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

    func testOpenAIResponseDecodingAndMapping() throws {
        let json = #"{"choices":[{"message":{"content":"{\"firstName\":\"Erika\",\"lastName\":\"Musterfrau\",\"company\":\"Beispiel AG\",\"jobTitle\":\"Leiterin Vertrieb\",\"phones\":[{\"id\":\"11111111-1111-1111-1111-111111111111\",\"type\":\"geschäftlich\",\"number\":\"+49 89 654321\"}],\"emails\":[{\"id\":\"22222222-2222-2222-2222-222222222222\",\"type\":\"geschäftlich\",\"address\":\"erika@beispiel.de\"},{\"id\":\"33333333-3333-3333-3333-333333333333\",\"type\":\"privat\",\"address\":\"erika@privat.de\"}],\"address\":{\"street\":\"Beispielweg 5\",\"zip\":\"80331\",\"city\":\"München\",\"country\":\"DE\"},\"website\":\"https://beispiel.de\",\"note\":\"\"}"}}]}"#
        let data = Data(json.utf8)

        let response = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        let responseContent = try XCTUnwrap(response.choices.first?.message.content)

        let parsed = try JSONDecoder().decode(ParsedContact.self, from: Data(responseContent.utf8))
        let contact = parsed.toContact(sourceSignature: "Signaturtext")

        XCTAssertEqual(contact.firstName, "Erika")
        XCTAssertEqual(contact.lastName, "Musterfrau")
        XCTAssertEqual(contact.company, "Beispiel AG")
        XCTAssertEqual(contact.jobTitle, "Leiterin Vertrieb")
        XCTAssertEqual(contact.phones.count, 1)
        XCTAssertEqual(contact.phones[0].type, .work)
        XCTAssertEqual(contact.phones[0].number, "+49 89 654321")
        XCTAssertEqual(contact.emails.count, 2)
        XCTAssertEqual(contact.emails[0].type, .work)
        XCTAssertEqual(contact.emails[1].type, .privateEmail)
        XCTAssertEqual(contact.emails[1].address, "erika@privat.de")
        XCTAssertEqual(contact.address.street, "Beispielweg 5")
        XCTAssertEqual(contact.address.zip, "80331")
        XCTAssertEqual(contact.address.city, "München")
        XCTAssertEqual(contact.website, "https://beispiel.de")
        XCTAssertEqual(contact.sourceSignature, "Signaturtext")
    }

    func testOpenAIEndpointAndModel() {
        XCTAssertEqual(OpenAIClient.endpoint.absoluteString, "https://api.openai.com/v1/chat/completions")
        XCTAssertEqual(OpenAIClient.model, "gpt-4o-mini")
    }

    func testContactSchemaIsValidJSON() {
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: AIParser.contactSchema))
    }
}
