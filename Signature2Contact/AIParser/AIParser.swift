import Foundation

enum AIParser {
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

    static func parse(signature: String, provider: AIProvider, apiKey: String) async throws -> Contact {
        switch provider {
        case .mistral:
            return try await MistralClient().parse(signature: signature, apiKey: apiKey)
        case .openAI:
            return try await OpenAIClient().parse(signature: signature, apiKey: apiKey)
        }
    }

    /// Kürzt einen rohen HTTP-Body für Fehlermeldungen auf ~800 Zeichen (v0.8.1).
    static func excerpt(_ raw: String, limit: Int = 800) -> String {
        raw.count > limit ? String(raw.prefix(limit)) : raw
    }

    /// Loggt die rohe HTTP-Antwort des KI-Servers per NSLog — AUSSCHLIESSLICH den
    /// Response-Body, nie den API-Key (Spec §7/§10). Sichtbar in Console.app (v0.8.1).
    static func logRawResponse(provider: String, status: Int, body: String) {
        NSLog("[%@] HTTP %d roher Response-Body (%d Zeichen): %@", provider, status, body.count, body)
    }
}

enum AIError: Error, LocalizedError {
    case invalidResponse(String)   // roher Response-Body (gekürzt, siehe AIParser.excerpt)
    case httpStatus(Int, String)
    case emptyResponse(String)     // roher Response-Body (gekürzt)
    case invalidJSON(String)
    case network(Error)

    var errorDescription: String? {
        switch self {
        case .invalidResponse(let raw):
            return "Ungültige Antwort vom KI-Server. Rohantwort (gekürzt): \(raw)"
        case .httpStatus(let code, let body):
            switch code {
            case 401, 403:
                return "API-Key ungültig oder nicht berechtigt (Fehler \(code)) — bitte den Key in den Einstellungen prüfen."
            case 429:
                return "Zu viele Anfragen an den KI-Server (429) — nach kurzem Warten wird automatisch erneut versucht."
            default:
                return "KI-Server meldet Fehler \(code): \(body)"
            }
        case .emptyResponse(let raw):
            return "KI-Server hat keinen Inhalt geliefert. Rohantwort (gekürzt): \(raw)"
        case .invalidJSON(let raw):
            return "KI-Antwort ist kein gültiges JSON: \(String(raw.prefix(200)))"
        case .network(let error):
            return "Netzwerkfehler: \(error.localizedDescription)"
        }
    }
}
