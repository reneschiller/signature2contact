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
        let (data, http): (Data, HTTPURLResponse) = try await Retry.perform {
            let (data, response): (Data, URLResponse)
            do {
                (data, response) = try await URLSession.shared.data(for: request)
            } catch {
                throw AIError.network(error)
            }
            guard let http = response as? HTTPURLResponse else {
                throw AIError.invalidResponse
            }
            guard (200..<300).contains(http.statusCode) else {
                throw AIError.httpStatus(http.statusCode, String(data: data, encoding: .utf8) ?? "")
            }
            return (data, http)
        }

        let decoded: MistralResponse
        do {
            decoded = try JSONDecoder().decode(MistralResponse.self, from: data)
        } catch {
            throw AIError.invalidResponse
        }
        guard let content = decoded.choices.first?.message.content, !content.isEmpty else {
            throw AIError.emptyResponse
        }

        do {
            let parsed = try JSONDecoder().decode(ParsedContact.self, from: Data(content.utf8))
            return parsed.toContact(sourceSignature: signature)
        } catch {
            throw AIError.invalidJSON(content)
        }
    }
}

struct MistralResponse: Codable {
    struct Choice: Codable {
        struct Message: Codable {
            let content: String
        }
        let message: Message
    }
    let choices: [Choice]
}
