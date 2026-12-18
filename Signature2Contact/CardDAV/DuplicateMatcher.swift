import Foundation

/// Ein bestehender iCloud-Kontakt inklusive href + etag seiner vCard-Ressource
/// (gebraucht für Merge-Vorschau und PUT mit If-Match, Spec §8 Punkt 6).
struct ExistingContact: Equatable {
    var contact: Contact
    var href: String
    var etag: String
}

/// Ergebnis der Duplikat-Prüfung: der bestehende Kontakt plus href/etag seiner vCard.
struct DuplicateMatch: Identifiable, Equatable {
    var contact: Contact
    var href: String
    var etag: String

    var id: String { href }
}

/// Duplikat-Erkennung für den iCloud-Upload (Spec §8):
/// exakte E-Mail OR gleiche Telefonnummer OR (Name + Firma).
enum DuplicateMatcher {

    /// Returns the first existing contact that matches, or nil.
    static func findDuplicate(of contact: Contact, in existing: [Contact]) -> Contact? {
        existing.first { matches(contact, $0) }
    }

    /// Wie oben, liefert aber href + etag der bestehenden vCard gleich mit (für Merge + If-Match-PUT).
    static func findDuplicate(of contact: Contact, in existing: [ExistingContact]) -> DuplicateMatch? {
        existing.first { matches(contact, $0.contact) }
            .map { DuplicateMatch(contact: $0.contact, href: $0.href, etag: $0.etag) }
    }

    static func matches(_ a: Contact, _ b: Contact) -> Bool {
        let emailsA = a.emails.map { normalizeEmail($0.address) }.filter { !$0.isEmpty }
        let emailsB = b.emails.map { normalizeEmail($0.address) }.filter { !$0.isEmpty }
        if !emailsA.isEmpty, !emailsB.isEmpty,
           !Set(emailsA).intersection(Set(emailsB)).isEmpty {
            return true
        }

        let phonesA = a.phones.map { normalizePhone($0.number) }.filter { !$0.isEmpty }
        let phonesB = b.phones.map { normalizePhone($0.number) }.filter { !$0.isEmpty }
        if !phonesA.isEmpty, !phonesB.isEmpty,
           !Set(phonesA).intersection(Set(phonesB)).isEmpty {
            return true
        }

        if !a.firstName.isEmpty, !a.lastName.isEmpty, !a.company.isEmpty,
           a.firstName.lowercased() == b.firstName.lowercased(),
           a.lastName.lowercased() == b.lastName.lowercased(),
           a.company.lowercased() == b.company.lowercased() {
            return true
        }

        return false
    }

    /// E-Mail-Vergleich: getrimmt und case-insensitive.
    static func normalizeEmail(_ address: String) -> String {
        address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Telefonnummer-Vergleich: nur Ziffern (und führendes +); "00"-Präfix wird zu "+".
    static func normalizePhone(_ number: String) -> String {
        let trimmed = number.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = ""
        for char in trimmed {
            if char.isNumber {
                result.append(char)
            } else if char == "+" && result.isEmpty {
                result.append(char)
            }
        }
        if result.hasPrefix("00") {
            result = "+" + String(result.dropFirst(2))
        }
        return result
    }
}
