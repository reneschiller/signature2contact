import XCTest
@testable import Signature2Contact

final class RetryTests: XCTestCase {

    /// Injizierte No-Op-Sleep-Closure — Tests warten nicht wirklich 1s/2s.
    private func noSleep(_ seconds: TimeInterval) async throws {}

    // MARK: - Retry-Verhalten mit injizierbarer Closure

    func testSuccessOnFirstAttemptDoesNotRetry() async throws {
        var calls = 0
        let value = try await Retry.perform(sleep: noSleep) {
            calls += 1
            return 42
        }
        XCTAssertEqual(value, 42)
        XCTAssertEqual(calls, 1)
    }

    func testSuccessAfterSecondFailure() async throws {
        var calls = 0
        let value = try await Retry.perform(maxRetries: 2, delays: [0, 0], sleep: noSleep) {
            calls += 1
            if calls < 3 {
                throw AIError.network(URLError(.notConnectedToInternet))
            }
            return "ok"
        }
        XCTAssertEqual(value, "ok")
        XCTAssertEqual(calls, 3, "Erfolg nach 2. Fehlversuch: 1 + 2 Wiederholungen")
    }

    func testGivesUpAfterMaxRetriesAndThrowsLastError() async throws {
        var calls = 0
        do {
            _ = try await Retry.perform(maxRetries: 2, delays: [0, 0], sleep: noSleep) {
                calls += 1
                throw AIError.httpStatus(503, "Service Unavailable")
            }
            XCTFail("nach 2 Wiederholungen muss der Fehler geworfen werden")
        } catch let error as AIError {
            guard case .httpStatus(let code, _) = error else {
                return XCTFail("falscher Fehlertyp: \(error)")
            }
            XCTAssertEqual(code, 503)
        }
        XCTAssertEqual(calls, 3, "1 initialer Versuch + 2 Wiederholungen")
    }

    func testDoesNotRetry4xx() async throws {
        var calls = 0
        do {
            _ = try await Retry.perform(maxRetries: 2, delays: [0, 0], sleep: noSleep) {
                calls += 1
                throw AIError.httpStatus(400, "Bad Request")
            }
            XCTFail("4xx darf nicht wiederholt werden")
        } catch {
            XCTAssertFalse(Retry.isRetryable(error))
        }
        XCTAssertEqual(calls, 1, "4xx: sofortiger Abbruch ohne Retry")
    }

    func testBackoffDelaysAreUsedInOrder() async throws {
        var slept: [TimeInterval] = []
        var calls = 0
        _ = try? await Retry.perform(maxRetries: 2, delays: [1, 2], sleep: { slept.append($0) }) {
            calls += 1
            throw CardDAVError.network(URLError(.timedOut))
        }
        XCTAssertEqual(slept, [1, 2], "Backoff 1s, 2s zwischen den Versuchen")
        XCTAssertEqual(calls, 3)
    }

    // MARK: - Klassifikation: was ist retry-fähig?

    func testRetryableStatusCodes() {
        XCTAssertTrue(Retry.isRetryableStatus(429))
        XCTAssertTrue(Retry.isRetryableStatus(500))
        XCTAssertTrue(Retry.isRetryableStatus(502))
        XCTAssertTrue(Retry.isRetryableStatus(503))
        XCTAssertFalse(Retry.isRetryableStatus(400))
        XCTAssertFalse(Retry.isRetryableStatus(401))
        XCTAssertFalse(Retry.isRetryableStatus(403))
        XCTAssertFalse(Retry.isRetryableStatus(404))
        XCTAssertFalse(Retry.isRetryableStatus(200))
    }

    func testIsRetryableForAIErrors() {
        XCTAssertTrue(Retry.isRetryable(AIError.network(URLError(.notConnectedToInternet))))
        XCTAssertTrue(Retry.isRetryable(AIError.httpStatus(429, "")))
        XCTAssertTrue(Retry.isRetryable(AIError.httpStatus(500, "")))
        XCTAssertFalse(Retry.isRetryable(AIError.httpStatus(400, "")))
        XCTAssertFalse(Retry.isRetryable(AIError.httpStatus(401, "")))
        XCTAssertFalse(Retry.isRetryable(AIError.invalidResponse("")))
        XCTAssertFalse(Retry.isRetryable(AIError.emptyResponse("")))
        XCTAssertFalse(Retry.isRetryable(AIError.invalidJSON("{}")))
    }

    func testIsRetryableForCardDAVErrors() {
        XCTAssertTrue(Retry.isRetryable(CardDAVError.network(URLError(.timedOut))))
        XCTAssertTrue(Retry.isRetryable(CardDAVError.httpStatus(429, "")))
        XCTAssertTrue(Retry.isRetryable(CardDAVError.httpStatus(507, "")))
        XCTAssertFalse(Retry.isRetryable(CardDAVError.httpStatus(404, "")))
        XCTAssertFalse(Retry.isRetryable(CardDAVError.invalidResponse))
        XCTAssertFalse(Retry.isRetryable(CardDAVError.discoveryFailed("x")))
        XCTAssertFalse(Retry.isRetryable(CardDAVError.xml("x")))
    }

    func testIsRetryableForRawURLError() {
        XCTAssertTrue(Retry.isRetryable(URLError(.networkConnectionLost)))
        XCTAssertFalse(Retry.isRetryable(NSError(domain: "other", code: 1)))
    }
}
