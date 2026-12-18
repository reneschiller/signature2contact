import Foundation

enum AIParser {
    static func parse(signature: String, provider: AIProvider, apiKey: String) async throws -> Contact {
        switch provider {
        case .mistral:
            return try await MistralClient().parse(signature: signature, apiKey: apiKey)
        case .openAI:
            throw AIError.unsupportedProvider(provider.rawValue)
        }
    }
}

enum AIError: Error, LocalizedError {
    case unsupportedProvider(String)
    case invalidResponse
    case httpStatus(Int, String)
    case emptyResponse
    case invalidJSON(String)
    case network(Error)

    var errorDescription: String? {
        switch self {
        case .unsupportedProvider(let p):
            return "Provider \(p) ist noch nicht angebunden (folgt nach Mistral)."
        case .invalidResponse:
            return "Ungültige Antwort vom KI-Server."
        case .httpStatus(let code, let body):
            return "KI-Server meldet Fehler \(code): \(body)"
        case .emptyResponse:
            return "KI-Server hat keinen Inhalt geliefert."
        case .invalidJSON(let raw):
            return "KI-Antwort ist kein gültiges JSON: \(String(raw.prefix(200)))"
        case .network(let error):
            return "Netzwerkfehler: \(error.localizedDescription)"
        }
    }
}
