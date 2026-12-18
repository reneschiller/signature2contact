import Foundation

/// Ziel eines Exports (Spec §11 Punkt 6: Export-Historie).
enum ExportDestination: String, Codable {
    case icloud = "iCloud"
    case vcf = ".vcf"
}

/// Ein Eintrag im Export-Verlauf: Zeitstempel, Kontaktname, Ziel (iCloud/.vcf),
/// href bzw. Dateipfad und Ergebnis (ok/fehler mit Meldung).
struct ExportHistoryEntry: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var contactName: String
    var destination: ExportDestination
    var target: String          // href der vCard (iCloud) oder Dateipfad (.vcf)
    var success: Bool
    var errorMessage: String?
}

/// Export-Historie in UserDefaults: die letzten ~20 Exporte, neueste zuerst.
/// `defaults` ist injizierbar, damit die Tests ein eigenes Suite-UserDefaults nutzen.
enum ExportHistory {

    static let maxEntries = 20
    private static let storageKey = "exportHistory"

    /// Alle gespeicherten Einträge, neueste zuerst.
    static func load(from defaults: UserDefaults = .standard) -> [ExportHistoryEntry] {
        guard let data = defaults.data(forKey: storageKey),
              let entries = try? JSONDecoder().decode([ExportHistoryEntry].self, from: data) else {
            return []
        }
        return entries
    }

    /// Hängt einen Eintrag vorne an und kürzt die Historie auf `maxEntries`.
    /// Rückgabe: die aktualisierte Liste.
    @discardableResult
    static func record(_ entry: ExportHistoryEntry, into defaults: UserDefaults = .standard) -> [ExportHistoryEntry] {
        var entries = load(from: defaults)
        entries.insert(entry, at: 0)
        if entries.count > maxEntries {
            entries = Array(entries.prefix(maxEntries))
        }
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: storageKey)
        }
        return entries
    }

    /// Convenience-Aufruf für die UI: legt einen Eintrag mit aktuellem Zeitstempel an.
    @discardableResult
    static func record(
        contact: Contact,
        destination: ExportDestination,
        target: String,
        success: Bool,
        errorMessage: String? = nil,
        into defaults: UserDefaults = .standard
    ) -> [ExportHistoryEntry] {
        record(
            ExportHistoryEntry(
                date: Date(),
                contactName: name(of: contact),
                destination: destination,
                target: target,
                success: success,
                errorMessage: errorMessage
            ),
            into: defaults
        )
    }

    static func clear(_ defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    /// Anzeigename eines Kontakts für den Verlauf ("Vorname Nachname" bzw. Fallback).
    static func name(of contact: Contact) -> String {
        let name = "\(contact.firstName) \(contact.lastName)".trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Unbekannter Kontakt" : name
    }
}
