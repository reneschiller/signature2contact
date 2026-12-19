import Foundation

/// Verbindungstests für die externen Dienste (Issue #2): AI-Provider
/// (einfacher GET-Call auf /v1/models mit Bearer-Key) und iCloud
/// (Authentifizierungsanfrage via PROPFIND Depth:0 auf den principal von
/// contacts.icloud.com — CardDAVClient/Discovery wird wiederverwendet).
/// Liefern nur einen ConnectionStatus; das Mapping liegt in ConnectionStatus.
enum ConnectionTester {

    /// Timeout für den Test — bewusst kurz, der Button soll schnell antworten.
    static let testTimeout: TimeInterval = 15

    /// GET /v1/models des jeweiligen Providers.
    static func modelsURL(for provider: AIProvider) -> URL {
        switch provider {
        case .mistral:
            return URL(string: "https://api.mistral.ai/v1/models")!
        case .openAI:
            return URL(string: "https://api.openai.com/v1/models")!
        }
    }

    /// Baut die Test-Anfrage (GET mit Bearer-Key) — ohne HTTP, in Tests prüfbar.
    static func modelsRequest(for provider: AIProvider, apiKey: String) -> URLRequest {
        var request = URLRequest(url: modelsURL(for: provider))
        request.httpMethod = "GET"
        request.timeoutInterval = testTimeout
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    /// Testet einen AI-Provider: GET /v1/models mit dem Bearer-Key aus der
    /// Keychain. Kein Retry — der Test soll bei einem Fehler sofort melden.
    static func testAI(provider: AIProvider, apiKey: String, session: URLSession = .shared) async -> ConnectionStatus {
        let request = modelsRequest(for: provider, apiKey: apiKey)
        do {
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return .unreachable
            }
            return ConnectionStatus.status(forHTTPStatus: http.statusCode)
        } catch {
            return ConnectionStatus.status(for: error)
        }
    }

    /// Testet die iCloud-Zugangsdaten: gleiche Discovery wie beim Upload —
    /// PROPFIND Depth:0 auf die Root von contacts.icloud.com → principal, dann
    /// PROPFIND Depth:0 auf den principal (CardDAVClient wiederverwenden).
    /// 401/403 → Zugangsdaten falsch.
    static func testICloud(appleId: String, appPassword: String, session: URLSession = .shared) async -> ConnectionStatus {
        let client = CardDAVClient(appleId: appleId, appPassword: appPassword, session: session)
        do {
            let principal = try await client.discoverPrincipal()
            _ = try await client.discoverHomeSet(principal: principal)
            return .connected
        } catch {
            return ConnectionStatus.status(for: error)
        }
    }
}
