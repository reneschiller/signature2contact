import XCTest
@testable import Signature2Contact

final class AIParserTests: XCTestCase {
    func testMistralResponseDecodingAndMapping() throws {
        let json = #"{"choices":[{"message":{"content":"{\"firstName\":\"Max\",\"lastName\":\"Mustermann\",\"company\":\"Muster GmbH\",\"jobTitle\":\"Entwickler\",\"phones\":[{\"id\":\"44444444-4444-4444-4444-444444444444\",\"type\":\"geschäftlich\",\"number\":\"+49 30 123456\"},{\"id\":\"55555555-5555-5555-5555-555555555555\",\"type\":\"mobil\",\"number\":\"+49 170 9876543\"}],\"emails\":[{\"id\":\"66666666-6666-6666-6666-666666666666\",\"type\":\"geschäftlich\",\"address\":\"max@muster.de\"}],\"address\":{\"street\":\"Musterstraße 1\",\"zip\":\"10115\",\"city\":\"Berlin\",\"country\":\"DE\"},\"website\":\"https://muster.de\",\"note\":\"\"}"}}]}"#
        let data = Data(json.utf8)

        let response = try JSONDecoder().decode(MistralResponse.self, from: data)
        let message = try XCTUnwrap(response.choices.first?.message)
        let responseContent = try XCTUnwrap(AIParser.contactJSONString(from: message))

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
        let message = try XCTUnwrap(response.choices.first?.message)
        let responseContent = try XCTUnwrap(AIParser.contactJSONString(from: message))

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

    // MARK: - v0.8.1 Troubleshooting/Instrumentierung

    /// ParsedContact-JSON (mit id-Feldern, wie die KI es laut Schema liefert).
    private static let parsedContactJSON = #"{"firstName":"Max","lastName":"Mustermann","company":"Muster GmbH","jobTitle":"Entwickler","phones":[{"id":"44444444-4444-4444-4444-444444444444","type":"mobil","number":"+49 170 9876543"}],"emails":[{"id":"66666666-6666-6666-6666-666666666666","type":"geschäftlich","address":"max@muster.de"}],"address":{"street":"Musterstraße 1","zip":"10115","city":"Berlin","country":"DE"},"website":"https://muster.de","note":""}"#

    func testMistralResponseWithNullContentFallsBackToParsed() throws {
        let json = "{\"choices\":[{\"message\":{\"content\":null,\"parsed\":\(Self.parsedContactJSON)}}]}"
        let data = Data(json.utf8)

        let response = try JSONDecoder().decode(MistralResponse.self, from: data)
        XCTAssertNil(response.choices.first?.message.content)
        XCTAssertNotNil(response.choices.first?.message.parsed)

        let contact = try MistralClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(contact.firstName, "Max")
        XCTAssertEqual(contact.lastName, "Mustermann")
        XCTAssertEqual(contact.phones.first?.number, "+49 170 9876543")
        XCTAssertEqual(contact.emails.first?.address, "max@muster.de")
        XCTAssertEqual(contact.sourceSignature, "Signaturtext")
    }

    func testOpenAIResponseWithNullContentFallsBackToParsed() throws {
        let json = "{\"choices\":[{\"message\":{\"content\":null,\"parsed\":\(Self.parsedContactJSON)}}]}"
        let data = Data(json.utf8)

        let response = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        XCTAssertNil(response.choices.first?.message.content)
        XCTAssertNotNil(response.choices.first?.message.parsed)

        let contact = try OpenAIClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(contact.firstName, "Max")
        XCTAssertEqual(contact.company, "Muster GmbH")
        XCTAssertEqual(contact.address.city, "Berlin")
    }

    func testBrokenEnvelopeThrowsInvalidResponseWithBodyExcerpt() {
        // HTTP 200, aber der Envelope passt nicht zu MistralResponse/OpenAIResponse.
        let json = #"{"error":{"message":"odd server reply"}}"#
        let data = Data(json.utf8)

        XCTAssertThrowsError(try MistralClient.parseResponse(data: data, sourceSignature: "s")) { error in
            guard case AIError.invalidResponse(let raw) = error else {
                return XCTFail("erwartet: invalidResponse, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("odd server reply"))
            XCTAssertTrue(error.localizedDescription.contains("odd server reply"),
                          "Fehlermeldung soll den Body-Ausschnitt enthalten")
        }
        XCTAssertThrowsError(try OpenAIClient.parseResponse(data: data, sourceSignature: "s")) { error in
            guard case AIError.invalidResponse(let raw) = error else {
                return XCTFail("erwartet: invalidResponse, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("odd server reply"))
        }

        // Kaputtes JSON (kein Envelope überhaupt) landet ebenfalls bei invalidResponse mit Body.
        let broken = Data(#"{"choices": ["#.utf8)
        XCTAssertThrowsError(try MistralClient.parseResponse(data: broken, sourceSignature: "s")) { error in
            guard case AIError.invalidResponse(let raw) = error else {
                return XCTFail("erwartet: invalidResponse, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("{\"choices\": ["))
        }
    }

    func testInvalidResponseExcerptIsTruncatedTo800Chars() {
        let longBody = "{\"error\":{\"message\":\"" + String(repeating: "x", count: 2000) + "\"}}"
        XCTAssertThrowsError(try MistralClient.parseResponse(data: Data(longBody.utf8), sourceSignature: "s")) { error in
            guard case AIError.invalidResponse(let raw) = error else {
                return XCTFail("erwartet: invalidResponse, bekommen: \(error)")
            }
            XCTAssertEqual(raw.count, 800)
            XCTAssertTrue(raw.hasPrefix("{\"error\":{\"message\":\""))
            XCTAssertTrue(error.localizedDescription.contains(raw),
                          "Fehlermeldung soll den gekürzten Body-Ausschnitt enthalten")
        }
    }

    func testNullContentWithoutParsedThrowsInvalidJSONWithRawBody() {
        let json = #"{"choices":[{"message":{"content":null}}]}"#
        XCTAssertThrowsError(try MistralClient.parseResponse(data: Data(json.utf8), sourceSignature: "s")) { error in
            guard case AIError.invalidJSON(let raw) = error else {
                return XCTFail("erwartet: invalidJSON, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("\"content\":null"))
        }
        XCTAssertThrowsError(try OpenAIClient.parseResponse(data: Data(json.utf8), sourceSignature: "s")) { error in
            guard case AIError.invalidJSON = error else {
                return XCTFail("erwartet: invalidJSON, bekommen: \(error)")
            }
        }
    }

    func testEmptyContentWithoutParsedThrowsEmptyResponseWithRawBody() {
        let json = #"{"choices":[{"message":{"content":""}}]}"#
        XCTAssertThrowsError(try MistralClient.parseResponse(data: Data(json.utf8), sourceSignature: "s")) { error in
            guard case AIError.emptyResponse(let raw) = error else {
                return XCTFail("erwartet: emptyResponse, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("\"content\":\"\""))
            XCTAssertTrue(error.localizedDescription.contains("Rohantwort"))
        }
    }

    // MARK: - v0.8.2 KI-Content als String ODER Block-Array dekodieren

    /// Echte Mistral-Rohantwort (gekürzt): `content` als Array von Content-Blöcken —
    /// zuerst ein thinking-Block, dann der text-Block mit dem JSON (v0.8.2).
    private static func mistralBlockArrayFixture() throws -> Data {
        let textValue = String(data: try JSONEncoder().encode(parsedContactJSON), encoding: .utf8)!
        let json = """
        {"id":"cmpl-123","object":"chat.completion","choices":[{"index":0,"message":{"role":"assistant","content":[{"type":"thinking","thinking":[{"type":"text","text":"Signatur analysieren …"}]},{"type":"text","text":\(textValue)}],"parsed":null},"finish_reason":"stop"}],"usage":{"prompt_tokens":10,"completion_tokens":50,"total_tokens":60,"completion_tokens_details":{"reasoning_tokens":30}}}
        """
        return Data(json.utf8)
    }

    func testMistralBlockArrayContentWithThinkingBlockDecodesToContact() throws {
        let data = try Self.mistralBlockArrayFixture()

        let response = try JSONDecoder().decode(MistralResponse.self, from: data)
        let message = try XCTUnwrap(response.choices.first?.message)
        guard case .blocks(let blocks) = message.content else {
            return XCTFail("content soll als Block-Array dekodiert werden, ist: \(String(describing: message.content))")
        }
        XCTAssertEqual(blocks.count, 2)
        XCTAssertEqual(blocks[0].type, "thinking")
        XCTAssertEqual(blocks[0].thinking?.first?.text, "Signatur analysieren …")
        XCTAssertEqual(blocks[1].type, "text")

        let jsonString = try XCTUnwrap(AIParser.contactJSONString(from: message))
        XCTAssertTrue(jsonString.contains("\"firstName\":\"Max\""))

        let contact = try MistralClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(contact.firstName, "Max")
        XCTAssertEqual(contact.lastName, "Mustermann")
        XCTAssertEqual(contact.phones.first?.number, "+49 170 9876543")
        XCTAssertEqual(contact.emails.first?.address, "max@muster.de")
        XCTAssertEqual(contact.address.city, "Berlin")
        XCTAssertEqual(contact.sourceSignature, "Signaturtext")

        // derselbe Envelope funktioniert über die zentrale ChatMessage auch im OpenAI-Client
        let openAIContact = try OpenAIClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(openAIContact.firstName, "Max")
    }

    func testParseResponseWithPlainStringContentStillWorks() throws {
        let textValue = String(data: try JSONEncoder().encode(Self.parsedContactJSON), encoding: .utf8)!
        let json = "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"content\":\(textValue)}}]}"
        let data = Data(json.utf8)

        let mistralContact = try MistralClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(mistralContact.firstName, "Max")
        let openAIContact = try OpenAIClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(openAIContact.firstName, "Max")
    }

    func testParsedOnlyWithoutContentKeyFallsBackToParsed() throws {
        let json = "{\"choices\":[{\"message\":{\"role\":\"assistant\",\"parsed\":\(Self.parsedContactJSON)}}]}"
        let data = Data(json.utf8)

        let mistralContact = try MistralClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(mistralContact.firstName, "Max")
        XCTAssertEqual(mistralContact.company, "Muster GmbH")
        let openAIContact = try OpenAIClient.parseResponse(data: data, sourceSignature: "Signaturtext")
        XCTAssertEqual(openAIContact.firstName, "Max")
    }

    func testNullContentAndNullParsedThrowsInvalidJSONWithRawBody() {
        let json = #"{"choices":[{"message":{"content":null,"parsed":null}}]}"#
        let data = Data(json.utf8)

        XCTAssertThrowsError(try MistralClient.parseResponse(data: data, sourceSignature: "s")) { error in
            guard case AIError.invalidJSON(let raw) = error else {
                return XCTFail("erwartet: invalidJSON, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("\"content\":null"))
        }
        XCTAssertThrowsError(try OpenAIClient.parseResponse(data: data, sourceSignature: "s")) { error in
            guard case AIError.invalidJSON(let raw) = error else {
                return XCTFail("erwartet: invalidJSON, bekommen: \(error)")
            }
            XCTAssertTrue(raw.contains("\"parsed\":null"))
        }
    }

    func testContactJSONStringPicksFirstTextBlockAndIgnoresThinking() throws {
        let json = #"{"role":"assistant","content":[{"type":"thinking","thinking":[{"type":"text","text":"..."}]},{"type":"text","text":"AAA"},{"type":"text","text":"BBB"}]}"#
        let message = try JSONDecoder().decode(ChatMessage.self, from: Data(json.utf8))
        XCTAssertEqual(AIParser.contactJSONString(from: message), "AAA")

        // leerer String bzw. nur thinking-Blöcke → nil
        XCTAssertNil(AIParser.contactJSONString(from: ChatMessage(role: "assistant", content: .string(""), parsed: nil)))
        let thinkingOnly = try JSONDecoder().decode(ChatMessage.self, from: Data(#"{"content":[{"type":"thinking","thinking":[]}]}"#.utf8))
        XCTAssertNil(AIParser.contactJSONString(from: thinkingOnly))
        XCTAssertNil(AIParser.contactJSONString(from: ChatMessage(role: nil, content: nil, parsed: nil)))
    }

    func testContentValueDecodesNullStringAndBlockArray() throws {
        let nullValue = try JSONDecoder().decode(ContentValue.self, from: Data("null".utf8))
        guard case .null = nullValue else { return XCTFail("null soll .null sein") }

        let stringValue = try JSONDecoder().decode(ContentValue.self, from: Data("\"hi\"".utf8))
        guard case .string("hi") = stringValue else { return XCTFail("String soll .string sein") }

        let blockValue = try JSONDecoder().decode(ContentValue.self, from: Data("[{\"type\":\"text\",\"text\":\"x\"}]".utf8))
        guard case .blocks(let blocks) = blockValue, blocks.count == 1, blocks[0].type == "text", blocks[0].text == "x" else {
            return XCTFail("Array soll .blocks sein")
        }

        // Encode-Roundtrip
        XCTAssertEqual(String(data: try JSONEncoder().encode(ContentValue.null), encoding: .utf8), "null")
        XCTAssertEqual(String(data: try JSONEncoder().encode(ContentValue.string("hi")), encoding: .utf8), "\"hi\"")
    }

    func testExcerptHelper() {
        XCTAssertEqual(AIParser.excerpt("kurz"), "kurz")
        let lang = String(repeating: "y", count: 1000)
        XCTAssertEqual(AIParser.excerpt(lang).count, 800)
        XCTAssertEqual(AIParser.excerpt(lang, limit: 10), "yyyyyyyyyy")
    }
}
