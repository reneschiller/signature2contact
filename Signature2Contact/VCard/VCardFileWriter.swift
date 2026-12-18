import AppKit
import Foundation
import UniformTypeIdentifiers

/// Saves a vCard string as a .vcf file via NSSavePanel.
/// Suggested file name: <Nachname>_<Vorname>.vcf
enum VCardFileWriter {
    static func save(vCard: String, for contact: Contact) -> URL? {
        let panel = NSSavePanel()
        guard let vcfType = UTType(filenameExtension: "vcf") else { return nil }
        panel.allowedContentTypes = [vcfType]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = suggestedFileName(for: contact)
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            try vCard.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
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

    /// Removes characters that are problematic in file names.
    private static func sanitize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
    }
}
