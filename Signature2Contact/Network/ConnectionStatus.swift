import Foundation

/// Der getestete Dienst (Issue #2) — nur für die Formulierung der Kurzursache.
enum ConnectionService: String {
    case ai = "KI-Dienst"
    case iCloud = "iCloud"
}

/// Ergebnis eines Verbindungstests (Issue #2) — eigene testbare Einheit:
/// reines Mapping HTTP-Status/Fehler → Status plus Kurzursache pro Dienst.
enum ConnectionStatus: Equatable {
    /// Noch nicht getestet.
    case notTested
    /// Kein API-Key / keine Zugangsdaten in der Keychain hinterlegt.
    case missingCredentials
    /// 2xx (inkl. 207 WebDAV-Multistatus) — Verbindung steht, Auth ok.
    case connected
    /// 401/403 — API-Key bzw. iCloud-Zugangsdaten falsch.
    case invalidCredentials
    /// Netzwerkfehler oder Timeout — Dienst nicht erreichbar.
    case unreachable
    /// 429 — Quota/Rate-Limit erschöpft.
    case quotaExhausted
    /// Alle anderen 4xx/5xx.
    case serverError(Int)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    /// Mapping HTTP-Status → Status (reine Funktion, ohne Netzwerk testbar).
    static func status(forHTTPStatus code: Int) -> ConnectionStatus {
        switch code {
        case 200..<300:
            return .connected
        case 401, 403:
            return .invalidCredentials
        case 429:
            return .quotaExhausted
        default:
            return .serverError(code)
        }
    }

    /// Mapping Fehler → Status: URLError (Netzwerk/Timeout) und die gewrappten
    /// Netzwerkfehler der Clients → .unreachable; HTTP-Fehler der Clients
    /// werden auf ihren Status abgebildet.
    static func status(for error: Error) -> ConnectionStatus {
        switch error {
        case let aiError as AIError:
            switch aiError {
            case .network:
                return .unreachable
            case .httpStatus(let code, _):
                return status(forHTTPStatus: code)
            default:
                return .unreachable
            }
        case let cardDAVError as CardDAVError:
            switch cardDAVError {
            case .network:
                return .unreachable
            case .httpStatus(let code, _):
                return status(forHTTPStatus: code)
            default:
                return .unreachable
            }
        default:
            // URLError (inkl. .timedOut) und alles Unbekannte: nicht erreichbar.
            return .unreachable
        }
    }

    /// Kurzursache für den Statusindikator in den Einstellungen (deutsch).
    func cause(for service: ConnectionService) -> String {
        switch self {
        case .notTested:
            return ""
        case .missingCredentials:
            return service == .ai ? "Kein API-Key hinterlegt" : "Keine Zugangsdaten hinterlegt"
        case .connected:
            return "Verbunden"
        case .invalidCredentials:
            return service == .ai ? "API-Key ungültig" : "Zugangsdaten falsch"
        case .unreachable:
            return service == .ai ? "Dienst nicht erreichbar" : "iCloud nicht erreichbar"
        case .quotaExhausted:
            return "Quota/Rate-Limit erschöpft"
        case .serverError(let code):
            return "Serverfehler \(code)"
        }
    }
}
