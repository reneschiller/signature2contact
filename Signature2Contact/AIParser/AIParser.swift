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

    // MARK: - KI-Content dekodieren (v0.8.2)

    /// Liefert den JSON-String des Kontakts aus einer Chat-Message — egal ob der
    /// Server `content` als String ODER als Array von Content-Blöcken liefert
    /// (Mistral `mistral-large-latest` mit `response_format json_schema` antwortet
    /// bei reasoning_tokens > 0 mit Block-Array inkl. thinking-Blöcken).
    /// - `.string(s)`: s (leerer String → nil)
    /// - `.blocks`: erster Block mit `type == "text"` und `text != nil` (thinking-Blöcke ignorieren)
    /// - `.null`/nil: nil
    static func contactJSONString(from message: ChatMessage) -> String? {
        guard let content = message.content else { return nil }
        switch content {
        case .string(let s):
            return s.isEmpty ? nil : s
        case .blocks(let blocks):
            return blocks.first(where: { $0.type == "text" && $0.text != nil })?.text
        case .null:
            return nil
        }
    }

    /// Dekodiert den Kontakt aus einer Chat-Message: zuerst ParsedContact aus dem
    /// content-JSON-String (String oder Block-Array), sonst das Structured-Outputs-
    /// Feld `message.parsed`. Liefert beides nil, wenn nichts dekodierbar ist.
    static func parsedContact(from message: ChatMessage) -> ParsedContact? {
        if let json = contactJSONString(from: message),
           let parsed = try? JSONDecoder().decode(ParsedContact.self, from: Data(json.utf8)) {
            return parsed
        }
        return message.parsed
    }
}

/// `content`-Feld einer Chat-Message: beim KI-Server String ODER Block-Array ODER null (v0.8.2).
enum ContentValue: Codable {
    case string(String)
    case blocks([ContentBlock])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let s = try? container.decode(String.self) {
            self = .string(s)
        } else if let blocks = try? container.decode([ContentBlock].self) {
            self = .blocks(blocks)
        } else {
            throw DecodingError.typeMismatch(
                ContentValue.self,
                DecodingError.Context(codingPath: decoder.codingPath,
                                      debugDescription: "content ist weder null, noch String, noch Block-Array")
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let s):
            try container.encode(s)
        case .blocks(let blocks):
            try container.encode(blocks)
        case .null:
            try container.encodeNil()
        }
    }

    var isNull: Bool {
        if case .null = self { return true }
        return false
    }
}

/// Ein Block des content-Arrays (z. B. `{"type":"text","text":"{...}"}` oder
/// `{"type":"thinking","thinking":[...]}`) — v0.8.2.
struct ContentBlock: Codable {
    let type: String?
    let text: String?
    let thinking: [ThinkingPart]?
}

/// Platzhalter, damit thinking-Blöcke der Mistral-Antwort dekodiert werden können (v0.8.2).
struct ThinkingPart: Codable {
    let type: String?
    let text: String?
}

/// `message` einer Chat-Completion-Antwort — zentral für beide KI-Clients (v0.8.2).
struct ChatMessage: Codable {
    let role: String?
    var content: ContentValue?
    let parsed: ParsedContact?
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
            // Issue #7: bekannte URLError-Codes (Zertifikat -1012/-1200…, Timeout,
            // keine Internetverbindung) bekommen eine eigene fachliche Meldung.
            if let message = URLErrorCause.userMessage(for: error) {
                return message
            }
            return "Netzwerkfehler: \(error.localizedDescription)"
        }
    }
}
