import Foundation

struct MistralClient {
    static let endpoint = URL(string: "https://api.mistral.ai/v1/chat/completions")!
    static let model = "mistral-large-latest"

    static let systemPrompt = """
    Du bist ein Parser für E-Mail-Signaturen. Extrahiere aus dem folgenden Signaturtext die Kontaktdaten der Person und antworte AUSSCHLIESSLICH mit einem JSON-Objekt, das exakt dem vorgegebenen JSON-Schema entspricht.

    Regeln:
    - Vorname und Nachname trennen, wenn möglich.
    - Telefonnummern: type "mobil" für Mobilnummern, "geschäftlich" für Firmen-/Festnetznummern, "privat" für private Festnetznummern, sonst "sonstige". Die Nummer als String übernehmen (Format beibehalten).
    - E-Mail-Adressen: type "geschäftlich", wenn die Domain zur Firma passt oder die Adresse offensichtlich beruflich ist, sonst "privat".
    - Adresse nur ausfüllen, wenn in der Signatur vorhanden (Straße, PLZ, Ort, Land).
    - Fehlende Felder leer lassen ("" bzw. leeres Array).
    - Antworte nur mit JSON, ohne Erklärungen, ohne Markdown-Fences.
    """

    static let contactSchema: [String: Any] = [
        "type": "object",
        "additionalProperties": false,
        "properties": [
            "firstName": ["type": "string"],
            "lastName": ["type": "string"],
            "company": ["type": "string"],
            "jobTitle": ["type": "string"],
            "phones": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "properties": [
                        "type": ["type": "string", "enum": PhoneType.allCases.map(\.rawValue)],
                        "number": ["type": "string"]
                    ],
                    "required": ["type", "number"]
                ]
            ],
            "emails": [
                "type": "array",
                "items": [
                    "type": "object",
                    "additionalProperties": false,
                    "properties": [
                        "type": ["type": "string", "enum": EmailType.allCases.map(\.rawValue)],
                        "address": ["type": "string"]
                    ],
                    "required": ["type", "address"]
                ]
            ],
            "address": [
                "type": "object",
                "additionalProperties": false,
                "properties": [
                    "street": ["type": "string"],
                    "zip": ["type": "string"],
                    "city": ["type": "string"],
                    "country": ["type": "string"]
                ],
                "required": ["street", "zip", "city", "country"]
            ],
            "website": ["type": "string"],
            "note": ["type": "string"]
        ],
        "required": ["firstName", "lastName", "company", "jobTitle", "phones", "emails", "address", "website", "note"]
    ]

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
                ["role": "system", "content": Self.systemPrompt],
                ["role": "user", "content": signature]
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "contact",
                    "strict": true,
                    "schema": Self.contactSchema
                ]
            ]
        ]
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw AIError.network(error)
        }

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
