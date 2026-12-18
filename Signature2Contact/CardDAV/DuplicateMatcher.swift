import Foundation

/// Duplikat-Erkennung für den iCloud-Upload (Spec §8):
/// exakte E-Mail OR gleiche Telefonnummer OR (Name + Firma).
enum DuplicateMatcher {

    /// Returns the first existing contact that matches, or nil.
    static func findDuplicate(of contact: Contact, in existing: [Contact]) -> Contact? {
        existing.first { matches(contact, $0) }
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
