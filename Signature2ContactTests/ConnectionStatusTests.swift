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

    func testURLErrorTimeoutIsOwnStatus() {
        // Issue #7: Timeout bekommt einen eigenen Status/Text, nicht "nicht erreichbar".
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.timedOut)), .timeout)
    }

    func testURLErrorNotConnectedIsUnreachable() {
        // -1009 (notConnectedToInternet) bleibt "nicht erreichbar".
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.notConnectedToInternet)), .unreachable)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(URLError.Code(rawValue: -1009))), .unreachable)
    }

    // MARK: - Zertifikatsfehler (Issue #7: NSURLError -1200/-1202… = Zertifikat nicht vertraut)

    func testURLErrorCertificateErrorsAreCertificateUntrusted() {
        // -1200…-1204 sind die symbolischen NSURLError-Zertifikats-Codes.
        for code in [-1200, -1201, -1202, -1203, -1204] {
            XCTAssertEqual(ConnectionStatus.status(for: URLError(URLError.Code(rawValue: code))),
                           .certificateUntrusted, "code \(code)")
        }
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.serverCertificateUntrusted)), .certificateUntrusted)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.secureConnectionFailed)), .certificateUntrusted)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.serverCertificateHasUnknownRoot)), .certificateUntrusted)
    }

    // MARK: - -1012 ist KEIN Zertifikatsfehler (Issue #7, korrigiert in v0.11.1)

    func testURLError1012IsUserCancelledAuthenticationNotCertificate() {
        // NSURLErrorUserCancelledAuthentication (-1012): iCloud antwortet auf Basic
        // Auth mit HTTP 401 + WWW-Authenticate-Challenge — URLSession meldet dann
        // -1012 (nicht -1202). Lokal verifiziert gegen contacts.icloud.com.
        XCTAssertEqual(URLError.Code.userCancelledAuthentication.rawValue, -1012)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(.userCancelledAuthentication)), .invalidCredentials)
        XCTAssertEqual(ConnectionStatus.status(for: URLError(URLError.Code(rawValue: -1012))), .invalidCredentials)
    }

    func testWrappedCertificateErrorsAreCertificateUntrusted() {
        // Der Upload wirft CardDAVError.network(URLError) — der innere Code
        // muss ausgepackt und korrekt klassifiziert werden (Issue #7).
        let certError = URLError(URLError.Code(rawValue: -1202))
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.network(certError)), .certificateUntrusted)
        XCTAssertEqual(ConnectionStatus.status(for: AIError.network(certError)), .certificateUntrusted)
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.network(URLError(.timedOut))), .timeout)
    }

    func testWrapped1012MapsToInvalidCredentials() {
        // Genau der im Verlauf des Owners beobachtete Fall: -1012 gewrappt in
        // CardDAVError.network → "Zugangsdaten falsch" (401), nicht Zertifikat.
        let authError = URLError(URLError.Code(rawValue: -1012))
        XCTAssertEqual(ConnectionStatus.status(for: CardDAVError.network(authError)), .invalidCredentials)
        XCTAssertEqual(ConnectionStatus.status(for: AIError.network(authError)), .invalidCredentials)
    }

    func testWrappedNetworkErrorsAreUnreachable() {
        XCTAssertEqual(ConnectionStatus.status(for: AIError.network(URLError(.networkConnectionLost))), .unreachable)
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
        // Issue #9: iCloud-Text nennt 401 + app-spezifisches Passwort
        let iCloudAuthCause = ConnectionStatus.invalidCredentials.cause(for: .iCloud)
        XCTAssertTrue(iCloudAuthCause.contains("Zugangsdaten falsch (401)"), iCloudAuthCause)
        XCTAssertTrue(iCloudAuthCause.contains("app-spezifisches Passwort"), iCloudAuthCause)
        XCTAssertTrue(iCloudAuthCause.contains("appleid.apple.com"), iCloudAuthCause)
        XCTAssertEqual(ConnectionStatus.unreachable.cause(for: .iCloud), "iCloud nicht erreichbar")
        XCTAssertEqual(ConnectionStatus.quotaExhausted.cause(for: .iCloud), "Quota/Rate-Limit erschöpft")
        XCTAssertEqual(ConnectionStatus.serverError(500).cause(for: .iCloud), "Serverfehler 500")
        XCTAssertEqual(ConnectionStatus.missingCredentials.cause(for: .iCloud), "Keine Zugangsdaten hinterlegt")
    }

    // MARK: - Kurzursache Zertifikat/Timeout (Issue #7)

    func testCertificateUntrustedCauseMentionsRootCAAndClock() {
        let aiCause = ConnectionStatus.certificateUntrusted.cause(for: .ai)
        let iCloudCause = ConnectionStatus.certificateUntrusted.cause(for: .iCloud)
        for cause in [aiCause, iCloudCause] {
            XCTAssertTrue(cause.contains("Server-Zertifikat nicht vertraut"), cause)
            XCTAssertTrue(cause.contains("Root-CA"), cause)
            XCTAssertTrue(cause.contains("Systemzeit"), cause)
        }
        // iCloud-Text nennt Systemeinstellungen/IT explizit
        XCTAssertTrue(iCloudCause.contains("Systemeinstellungen"), iCloudCause)
    }

    func testTimeoutCauseTexts() {
        XCTAssertEqual(ConnectionStatus.timeout.cause(for: .ai), "Zeitüberschreitung — Dienst antwortet nicht")
        XCTAssertEqual(ConnectionStatus.timeout.cause(for: .iCloud), "Zeitüberschreitung — iCloud antwortet nicht")
    }

    // MARK: - URLErrorCause (reines Mapping, Issue #7)

    func testURLErrorCauseCertificateDetection() {
        XCTAssertTrue(URLErrorCause.isCertificateError(URLError(URLError.Code(rawValue: -1202))))
        XCTAssertTrue(URLErrorCause.isCertificateError(URLError(.secureConnectionFailed)))
        XCTAssertFalse(URLErrorCause.isCertificateError(URLError(URLError.Code(rawValue: -1012))))
        XCTAssertFalse(URLErrorCause.isCertificateError(URLError(.timedOut)))
        XCTAssertFalse(URLErrorCause.isCertificateError(URLError(.notConnectedToInternet)))
        XCTAssertFalse(URLErrorCause.isCertificateError(CardDAVError.xml("x")))
    }

    func testURLErrorCauseCancelledAuthenticationDetection() {
        XCTAssertTrue(URLErrorCause.isCancelledAuthentication(URLError(.userCancelledAuthentication)))
        XCTAssertTrue(URLErrorCause.isCancelledAuthentication(URLError(URLError.Code(rawValue: -1012))))
        XCTAssertFalse(URLErrorCause.isCancelledAuthentication(URLError(.serverCertificateUntrusted)))
        XCTAssertFalse(URLErrorCause.isCancelledAuthentication(CardDAVError.xml("x")))
    }

    func testURLErrorCauseTimeoutDetection() {
        XCTAssertTrue(URLErrorCause.isTimeout(URLError(.timedOut)))
        XCTAssertFalse(URLErrorCause.isTimeout(URLError(URLError.Code(rawValue: -1012))))
    }

    func testURLErrorCauseUserMessages() {
        // -1012 (userCancelledAuthentication): 401-Meldung mit Zugangsdaten-Hinweis
        let authMessage = URLErrorCause.userMessage(for: URLError(URLError.Code(rawValue: -1012)))
        XCTAssertNotNil(authMessage)
        XCTAssertTrue(authMessage!.contains("401"), authMessage!)
        XCTAssertTrue(authMessage!.contains("Zugangsdaten"), authMessage!)

        let certMessage = URLErrorCause.userMessage(for: URLError(URLError.Code(rawValue: -1202)))
        XCTAssertNotNil(certMessage)
        XCTAssertTrue(certMessage!.contains("Server-Zertifikat nicht vertraut"))
        XCTAssertTrue(certMessage!.contains("Root-CA"))

        let timeoutMessage = URLErrorCause.userMessage(for: URLError(.timedOut))
        XCTAssertNotNil(timeoutMessage)
        XCTAssertTrue(timeoutMessage!.contains("Zeitüberschreitung"))

        let offlineMessage = URLErrorCause.userMessage(for: URLError(.notConnectedToInternet))
        XCTAssertEqual(offlineMessage, "Keine Internetverbindung.")

        // Unbekannter Code und Nicht-URLError → nil (Fallback greift)
        XCTAssertNil(URLErrorCause.userMessage(for: URLError(.badURL)))
        XCTAssertNil(URLErrorCause.userMessage(for: CardDAVError.xml("x")))
    }

    func testNetworkErrorDescriptionsUseURLErrorCause() {
        // Verlauf/Alert (Issue #7): -1012 → 401/Zugangsdaten, -1202 → Zertifikats-Text.
        let authError = CardDAVError.network(URLError(URLError.Code(rawValue: -1012)))
        XCTAssertTrue(authError.errorDescription!.contains("401"), authError.errorDescription!)
        let certError = CardDAVError.network(URLError(.serverCertificateUntrusted))
        XCTAssertTrue(certError.errorDescription!.contains("Server-Zertifikat nicht vertraut"))
        let aiCertError = AIError.network(URLError(.serverCertificateUntrusted))
        XCTAssertTrue(aiCertError.errorDescription!.contains("Server-Zertifikat nicht vertraut"))
        let timeoutError = CardDAVError.network(URLError(.timedOut))
        XCTAssertTrue(timeoutError.errorDescription!.contains("Zeitüberschreitung"))
        // Unbekannter Netzwerkfehler: generischer Fallback bleibt erhalten
        let other = CardDAVError.network(URLError(.networkConnectionLost))
        XCTAssertTrue(other.errorDescription!.hasPrefix("Netzwerkfehler:"))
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
        XCTAssertFalse(ConnectionStatus.certificateUntrusted.isConnected)
        XCTAssertFalse(ConnectionStatus.timeout.isConnected)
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
