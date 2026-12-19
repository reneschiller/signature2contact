import XCTest
@testable import Signature2Contact

/// Unit-Tests für das Status-Mapping der Verbindungstests (Issue #2).
/// HTTP selbst wird NICHT getestet — nur das Mapping Status/Fehler →
/// ConnectionStatus + Kurzursache und das Request-Building.
final class ConnectionStatusTests: XCTestCase {

    // MARK: - HTTP-Status → Status

    func testStatus2xxIsConnected() {
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 200), .connected)
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 204), .connected)
    }

    func testStatus207IsConnected() {
        // 207 = WebDAV-Multistatus (iCloud PROPFIND)
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 207), .connected)
    }

    func testStatus401And403AreInvalidCredentials() {
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 401), .invalidCredentials)
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 403), .invalidCredentials)
    }

    func testStatus429IsQuotaExhausted() {
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 429), .quotaExhausted)
    }

    func testOther4xxAnd5xxAreServerError() {
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 400), .serverError(400))
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 404), .serverError(404))
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 500), .serverError(500))
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 502), .serverError(502))
        XCTAssertEqual(ConnectionStatus.status(forHTTPStatus: 503), .serverError(503))
    }

    // MARK: - Fehler → Status (Netzwerk/Timeout)

    func testURLErrorNetworkIsUnreachable() {
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.notConnectedToInternet)), .unreachable)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.networkConnectionLost)), .unreachable)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.cannotConnectToHost)), .unreachable)
    }

    func testURLErrorTimeoutIsUnreachable() {
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.timedOut)), .unreachable)
    }

    func testWrappedNetworkErrorsAreUnreachable() {
        XCTAssertEqual(ConnectionStatus.status(for: AIError.network(URLError(.timedOut))), .unreachable)
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.network(URLError(.notConnectedToInternet))), .unreachable)
    }

    func testWrappedHTTPStatusErrorsMapToStatus() {
        XCTAssertEqual(ConnectionStatus.status(for: AIError.httpStatus(401, "")), .invalidCredentials)
        XCTAssertEqual(ConnectionStatus.status(for: AIError.httpStatus(403, "")), .invalidCredentials)
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.httpStatus(401, "")), .invalidCredentials)
        XCTAssertEqual(ConnectionStatus.status(for: AIError.httpStatus(429, "")), .quotaExhausted)
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.httpStatus(500, "")), .serverError(500))
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.httpStatus(207, "")), .connected)
    }

    // MARK: - Kurzursache pro Dienst

    func testCauseTextsForAI() {
        XCTAssertEqual(ConnectionStatus.connected.cause(for: .ai), "Verbunden")
        XCTAssertEqual(ConnectionStatus.invalidCredentials.cause(for: .ai), "API-Key ungültig")
        XCTAssertEqual(ConnectionStatus.unreachable.cause(for: .ai), "Dienst nicht erreichbar")
        XCTAssertEqual(ConnectionStatus.quotaExhausted.cause(for: .ai), "Quota/Rate-Limit erschöpft")
        XCTAssertEqual(ConnectionStatus.serverError(503).cause(for: .ai), "Serverfehler 503")
        XCTAssertEqual(ConnectionStatus.missingCredentials.cause(for: .ai), "Kein API-Key hinterlegt")
    }

    func testCauseTextsForICloud() {
        XCTAssertEqual(ConnectionStatus.connected.cause(for: .iCloud), "Verbunden")
        XCTAssertEqual(ConnectionStatus.invalidCredentials.cause(for: .iCloud), "Zugangsdaten falsch")
        XCTAssertEqual(ConnectionStatus.unreachable.cause(for: .iCloud), "iCloud nicht erreichbar")
        XCTAssertEqual(ConnectionStatus.quotaExhausted.cause(for: .iCloud), "Quota/Rate-Limit erschöpft")
        XCTAssertEqual(ConnectionStatus.serverError(500).cause(for: .iCloud), "Serverfehler 500")
        XCTAssertEqual(ConnectionStatus.missingCredentials.cause(for: .iCloud), "Keine Zugangsdaten hinterlegt")
    }

    func testNotTestedHasEmptyCause() {
        XCTAssertEqual(ConnectionStatus.notTested.cause(for: .ai), "")
        XCTAssertEqual(ConnectionStatus.notTested.cause(for: .iCloud), "")
    }

    // MARK: - isConnected

    func testIsConnectedOnlyForConnected() {
        XCTAssertTrue(ConnectionStatus.connected.isConnected)
        XCTAssertFalse(ConnectionStatus.notTested.isConnected)
        XCTAssertFalse(ConnectionStatus.missingCredentials.isConnected)
        XCTAssertFalse(ConnectionStatus.invalidCredentials.isConnected)
        XCTAssertFalse(ConnectionStatus.unreachable.isConnected)
        XCTAssertFalse(ConnectionStatus.quotaExhausted.isConnected)
        XCTAssertFalse(ConnectionStatus.serverError(500).isConnected)
    }

    // MARK: - Request-Building der AI-Tests (ohne HTTP)

    func testModelsURLsPerProvider() {
        XCTAssertEqual(ConnectionTester.modelsURL(for: .mistral).absoluteString, "https://api.mistral.ai/v1/models")
        XCTAssertEqual(ConnectionTester.modelsURL(for: .openAI).absoluteString, "https://api.openai.com/v1/models")
    }

    func testModelsRequestBuildsGETWithBearerKey() {
        let request = ConnectionTester.modelsRequest(for: .mistral, apiKey: "test-key")
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.absoluteString, "https://api.mistral.ai/v1/models")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-key")
        XCTAssertEqual(request.timeoutInterval, ConnectionTester.testTimeout)

        let openAIRequest = ConnectionTester.modelsRequest(for: .openAI, apiKey: "sk-test")
        XCTAssertEqual(openAIRequest.url?.absoluteString, "https://api.openai.com/v1/models")
        XCTAssertEqual(openAIRequest.value(forHTTPHeaderField: "Authorization"), "Bearer sk-test")
    }
}
