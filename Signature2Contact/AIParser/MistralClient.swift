import Foundation

struct MistralClient {
    static let endpoint = URL(string: "https://api.mistral.ai/v1/chat/completions")!
    static let model = "mistral-large-latest"

    func parse(signature: String, apiKey: String) async throws -> Contact {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": Self.model,
            "temperature": 0.0,
            "messages": [
                ["role": "system", "content": AIParser.systemPrompt],
                ["role": "user", "content": signature]
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "contact",
                    "strict": true,
                    "schema": AIParser.contactSchema
                ]
            ]
        ]
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw AIError.network(error)
        }

        // Netzwerkfehler und HTTP 429/5xx werden mit Backoff wiederholt (Spec §11 Punkt 6).
        let (data, _): (Data, HTTPURLResponse) = try await Retry.perform {
            let (data, response): (Data, URLResponse)
            do {
                (data, response) = try await URLSession.shared.data(for: request)
            } catch {
                throw AIError.network(error)
            }
            guard let http = response as? HTTPURLResponse else {
                throw AIError.invalidResponse("<keine HTTP-Antwort>")
            }
            // Rohen Body loggen (nur Body, nie den Key!) — Troubleshooting v0.8.1.
            let rawBody = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
            AIParser.logRawResponse(provider: "Mistral", status: http.statusCode, body: rawBody)
            guard (200..<300).contains(http.statusCode) else {
                throw AIError.httpStatus(http.statusCode, rawBody)
            }
            return (data, http)
        }
        return try Self.parseResponse(data: data, sourceSignature: signature)
    }

    /// Dekodiert die rohe HTTP-Antwort (2xx) und mappt sie auf Contact.
    /// Reine Funktion ohne Netzwerk, damit Fixtures in AIParserTests testbar sind (v0.8.1).
    static func parseResponse(data: Data, sourceSignature: String) throws -> Contact {
        let rawBody = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
        let decoded: MistralResponse
        do {
            decoded = try JSONDecoder().decode(MistralResponse.self, from: data)
        } catch {
            throw AIError.invalidResponse(AIParser.excerpt(rawBody))
        }
        let message = decoded.choices.first?.message
        // v0.8.2: content als String ODER Block-Array (Mistral mit thinking-Blöcken) → JSON →
        // ParsedContact; wenn nil → Fallback auf das Structured-Outputs-Feld `message.parsed`.
        if let message, let parsed = AIParser.parsedContact(from: message) {
            return parsed.toContact(sourceSignature: sourceSignature)
        }
        // content vorhanden, aber leer ("" bzw. Block-Array ohne text-Block) → emptyResponse.
        if let message,
           let content = message.content,
           !content.isNull,
           AIParser.contactJSONString(from: message) == nil {
            throw AIError.emptyResponse(AIParser.excerpt(rawBody))
        }
        throw AIError.invalidJSON(AIParser.excerpt(rawBody))
    }
}

struct MistralResponse: Codable {
    struct Choice: Codable {
        let message: ChatMessage
    }
    let choices: [Choice]
}
