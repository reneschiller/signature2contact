import Foundation

/// Der getestete Dienst (Issue #2) — nur für die Formulierung der Kurzursache.
enum ConnectionService: String {
    case ai = "KI-Dienst"
    case iCloud = "iCloud"
}

/// Reines Mapping bekannter URLError-Codes → fachliche Ursache (Issue #7).
/// Gemeinsame Basis für `ConnectionStatus` (Verbindungstest) und die `.network`-Fälle
/// von `AIError`/`CardDAVError` (Statuszeile/Verlauf). Reine Funktion, ohne Netzwerk testbar.
enum URLErrorCause {

    /// TLS-/Zertifikatsfehler — typische Ursachen: Firmen-MITM-Proxy ohne Root-CA
    /// im System-Keychain ODER falsche Systemzeit (Zertifikat außerhalb des
    /// Gültigkeitsfensters). -1200…-1204 sind die symbolischen NSURLError-
    /// Zertifikats-Codes.
    static let certificateErrorCodes: Set<Int> = [
        URLError.Code.secureConnectionFailed.rawValue,          // -1200
        URLError.Code.serverCertificateHasBadDate.rawValue,     // -1201 (Systemzeit!)
        URLError.Code.serverCertificateUntrusted.rawValue,      // -1202
        URLError.Code.serverCertificateHasUnknownRoot.rawValue,  // -1203
        URLError.Code.serverCertificateNotYetValid.rawValue,    // -1204
    ]

    /// Ist der Fehler ein TLS-/Zertifikatsfehler (Server-Zertifikat nicht vertraut)?
    static func isCertificateError(_ error: Error) -> Bool {
        guard let urlError = error as? URLError else { return false }
        return certificateErrorCodes.contains(urlError.code.rawValue)
    }

    /// Ist der Fehler ein Timeout?
    static func isTimeout(_ error: Error) -> Bool {
        (error as? URLError)?.code == .timedOut
    }

    /// NSURLErrorUserCancelledAuthentication (-1012): NICHT Zertifikatsfehler, sondern
    /// „Anmeldung abgebrochen". Tritt bei iCloud auf, wenn der Server auf Basic Auth mit
    /// HTTP 401 + WWW-Authenticate antwortet (z. B. Apple-ID nicht iCloud-fähig oder
    /// app-spezifisches Passwort falsch) — URLSession meldet dann -1012 statt der 401.
    /// (Verifiziert lokal: SecTrust wertet die Apple-Kette als gültig aus, curl sieht 401.)
    static func isCancelledAuthentication(_ error: Error) -> Bool {
        (error as? URLError)?.code == .userCancelledAuthentication
    }

    /// Deutsche Meldung für bekannte URLError-Codes (Auth abgelehnt/Zertifikat/Timeout/
    /// keine Internetverbindung), sonst nil — dann greift die generische Fallback-Meldung.
    static func userMessage(for error: Error) -> String? {
        guard let urlError = error as? URLError else { return nil }
        if isCancelledAuthentication(urlError) {
            return "Anmeldung vom Server abgelehnt (HTTP 401) — Zugangsdaten falsch. iCloud: Apple-ID + app-spezifisches Passwort prüfen (die Apple-ID muss iCloud-fähig sein, z. B. @icloud.com)."
        }
        if isCertificateError(urlError) {
            return "Server-Zertifikat nicht vertraut — evtl. Firmennetz/Proxy: Root-CA im System-Keychain installieren (Systemeinstellungen bzw. IT) und Systemzeit prüfen."
        }
        if isTimeout(urlError) {
            return "Zeitüberschreitung — der Server antwortet nicht (Timeout). Internetverbindung prüfen und erneut versuchen."
        }
        if urlError.code == .notConnectedToInternet {
            return "Keine Internetverbindung."
        }
        return nil
    }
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
    /// Netzwerkfehler ohne eigene Ursache — Dienst nicht erreichbar (z. B. -1009).
    case unreachable
    /// 429 — Quota/Rate-Limit erschöpft.
    case quotaExhausted
    /// Alle anderen 4xx/5xx.
    case serverError(Int)
    /// TLS-/Zertifikatsfehler (Issue #7): URLError -1200/-1202/-1203/-1204 —
    /// Server-Zertifikat nicht vertraut, typisch Firmen-Proxy ohne Root-CA im
    /// System-Keychain oder falsche Systemzeit.
    case certificateUntrusted
    /// Zeitüberschreitung (URLError .timedOut, -1001) — eigener Text statt "nicht erreichbar".
    case timeout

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

    /// Mapping Fehler → Status: der innere URLError der gewrappten Netzwerkfehler
    /// (.network von AIError/CardDAVError) wird ausgepackt und einzeln klassifiziert
    /// (Issue #7: -1200/-1202… → .certificateUntrusted, -1012 userCancelledAuthentication
    /// → .invalidCredentials [iCloud antwortet 401 mit Basic-Challenge], -1001 → .timeout,
    /// sonst .unreachable); HTTP-Fehler der Clients werden auf ihren Status abgebildet.
    static func status(for error: Error) -> ConnectionStatus {
        switch error {
        case let aiError as AIError:
            switch aiError {
            case .network(let inner):
                return status(for: inner)
            case .httpStatus(let code, _):
                return status(forHTTPStatus: code)
            default:
                return .unreachable
            }
        case let cardDAVError as CardDAVError:
            switch cardDAVError {
            case .network(let inner):
                return status(for: inner)
            case .httpStatus(let code, _):
                return status(forHTTPStatus: code)
            default:
                return .unreachable
            }
        case let urlError as URLError:
            if URLErrorCause.isCertificateError(urlError) {
                return .certificateUntrusted
            }
            if URLErrorCause.isCancelledAuthentication(urlError) {
                return .invalidCredentials
            }
            if URLErrorCause.isTimeout(urlError) {
                return .timeout
            }
            return .unreachable
        default:
            // Alles Unbekannte: nicht erreichbar.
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
            // Issue #9: iCloud-401 kurz begründen — häufige Ursachen: Apple-ID nicht
            // iCloud-fähig oder normales Passwort statt app-spezifischem Passwort.
            return service == .ai
                ? "API-Key ungültig"
                : "Zugangsdaten falsch (401) — iCloud-fähige Apple-ID + app-spezifisches Passwort (appleid.apple.com) nötig"
        case .unreachable:
            return service == .ai ? "Dienst nicht erreichbar" : "iCloud nicht erreichbar"
        case .quotaExhausted:
            return "Quota/Rate-Limit erschöpft"
        case .serverError(let code):
            return "Serverfehler \(code)"
        case .certificateUntrusted:
            return service == .ai
                ? "Server-Zertifikat nicht vertraut — evtl. Firmennetz/Proxy: Root-CA im System-Keychain installieren, Systemzeit prüfen"
                : "Server-Zertifikat nicht vertraut — evtl. Firmennetz/Proxy: Root-CA im System-Keychain installieren (Systemeinstellungen bzw. IT), Systemzeit prüfen"
        case .timeout:
            return service == .ai ? "Zeitüberschreitung — Dienst antwortet nicht" : "Zeitüberschreitung — iCloud antwortet nicht"
        }
    }
}
