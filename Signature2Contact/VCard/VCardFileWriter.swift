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
            try vCard.write(to: url, atomically: true, encoding: .utf8)
            return .saved(url)
        } catch {
            return .failed(error)
        }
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
