import AppKit
import Foundation
import UniformTypeIdentifiers

/// Ergebnis des .vcf-Speicherns (abgebrochen vs. fehlgeschlagen — für die
/// Export-Historie mit Ergebnis ok/fehler, Spec §11 Punkt 6).
enum VCardSaveResult {
    case saved(URL)
    case cancelled
    case failed(Error)
}

/// Saves a vCard string as a .vcf file via NSSavePanel.
/// Suggested file name: <Nachname>_<Vorname>.vcf
enum VCardFileWriter {
    /// UTF-8-BOM (EF BB BF) — Kennzeichnung der Datei als UTF-8. Ohne BOM kann
    /// Software ohne UTF-8-Autoerkennung die Bytes als MacRoman lesen
    /// („Straße“ → „Stra√üe“, Issue #10).
    static let utf8BOM = Data([0xEF, 0xBB, 0xBF])

    static func save(vCard: String, for contact: Contact) -> VCardSaveResult {
        let panel = NSSavePanel()
        guard let vcfType = UTType(filenameExtension: "vcf") else {
            return .failed(VCardFileWriterError.unsupportedType)
        }
        panel.allowedContentTypes = [vcfType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = suggestedFileName(for: contact)
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
        do {
            try write(vCard: vCard, to: url)
            return .saved(url)
        } catch {
            return .failed(error)
        }
    }

    /// Schreibt die vCard als UTF-8 MIT BOM (vCard 4.0 ist UTF-8, RFC 6350 §3.3;
    /// Issue #10). Eigene Funktion ohne NSSavePanel, damit der Datei-Inhalt
    /// (Bytes) in Unit-Tests prüfbar ist.
    static func write(vCard: String, to url: URL) throws {
        try (utf8BOM + Data(vCard.utf8)).write(to: url, options: .atomic)
    }

    static func suggestedFileName(for contact: Contact) -> String {
        let last = sanitize(contact.lastName)
        let first = sanitize(contact.firstName)
        let base: String
        if last.isEmpty && first.isEmpty {
            base = "Kontakt"
        } else {
            base = "\(last)_\(first)".trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        }
        return base + ".vcf"
    }

    enum VCardFileWriterError: Error, LocalizedError {
        case unsupportedType

        var errorDescription: String? {
            "Der .vcf-Dateityp wird von diesem System nicht unterstützt."
        }
    }

    /// Removes characters that are problematic in file names.
    private static func sanitize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
    }
}
