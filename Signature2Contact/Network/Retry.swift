import Foundation

/// Zentrale Retry-Logik für ausgehende Netzwerk-Calls (Spec §11 Punkt 6):
/// Netzwerkfehler und HTTP 429/5xx werden bis zu `maxRetries` Mal wiederholt
/// (Backoff: 1s, 2s), 4xx-Fehler nicht. `sleep` und `isRetryable` sind
/// injizierbar, damit die Logik ohne echte Wartezeit testbar ist.
enum Retry {

    static let defaultMaxRetries = 2
    static let defaultDelays: [TimeInterval] = [1.0, 2.0]

    /// 429 (Too Many Requests) und 5xx sind transient — ein Retry lohnt sich.
    /// 4xx (z. B. 400, 401, 403) sind fachliche Fehler — kein Retry.
    static func isRetryableStatus(_ code: Int) -> Bool {
        code == 429 || code >= 500
    }

    /// Ist der Fehler transient (Netzwerkfehler oder HTTP 429/5xx)?
    static func isRetryable(_ error: Error) -> Bool {
        switch error {
        case let aiError as AIError:
            switch aiError {
            case .network:
                return true
            case .httpStatus(let code, _):
                return isRetryableStatus(code)
            default:
                return false
            }
        case let cardDAVError as CardDAVError:
            switch cardDAVError {
            case .network:
                return true
            case .httpStatus(let code, _):
                return isRetryableStatus(code)
            default:
                return false
            }
        case is URLError:
            return true
        default:
            return false
        }
    }

    /// Führt `operation` aus; bei wiederholbarem Fehler bis zu `maxRetries`
    /// Wiederholungen mit Backoff (`delays[attempt]`, 1s, 2s). Wirft sonst den
    /// letzten Fehler unverändert weiter.
    @discardableResult
    static func perform<Output>(
        maxRetries: Int = defaultMaxRetries,
        delays: [TimeInterval] = defaultDelays,
        isRetryable: (Error) -> Bool = Self.isRetryable,
        sleep: (TimeInterval) async throws -> Void = Self.sleep,
        operation: () async throws -> Output
    ) async throws -> Output {
        var attempt = 0
        while true {
            do {
                return try await operation()
            } catch {
                guard attempt < maxRetries, isRetryable(error) else { throw error }
                let delay = delays.isEmpty ? 0 : delays[min(attempt, delays.count - 1)]
                try await sleep(delay)
                attempt += 1
            }
        }
    }

    /// Echter Backoff-Sleep (in Produktion); in Tests injizierte No-Op-Closure.
    static func sleep(_ seconds: TimeInterval) async throws {
        try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}
