import Foundation

/// Eine Zeile im Merge-Dialog (Spec §9): ein Feld mit dem Wert im bestehenden
/// Kontakt ("In iCloud") und dem Wert im neuen Kontakt ("Neu") plus Approve/Deny.
struct MergeRow: Identifiable, Equatable {
    let id: String
    let label: String
    let existingValue: String
    let incomingValue: String
    var approved: Bool
}

/// Merge-Logik für Duplikate (Spec §9): Feldvergleich bestehend vs. neu, pro Feld
/// Approve/Deny. Default-Regel: Feld übernehmen, wenn im bestehenden Kontakt leer.
/// Ergebnis: gemergter Contact, id/uid des bestehenden Kontakts bleibt erhalten.
enum ContactMerger {

    /// Baut die Merge-Zeilen inkl. Default-Approve (Spec §9: übernehmen, wenn im
    /// bestehenden Kontakt leer; Telefon-/E-Mail-Einträge, die es dort schon gibt,
    /// werden nicht erneut übernommen).
    static func makeRows(existing: Contact, incoming: Contact) -> [MergeRow] {
        var rows: [MergeRow] = []

        func scalar(_ id: String, _ label: String, _ existing: String, _ incoming: String) {
            let trimmed = existing.trimmingCharacters(in: .whitespacesAndNewlines)
            rows.append(MergeRow(id: id, label: label, existingValue: existing,
                                 incomingValue: incoming, approved: trimmed.isEmpty))
        }

        scalar("firstName", "Vorname", existing.firstName, incoming.firstName)
        scalar("lastName", "Nachname", existing.lastName, incoming.lastName)
        scalar("company", "Firma", existing.company, incoming.company)
        scalar("jobTitle", "Position", existing.jobTitle, incoming.jobTitle)
        scalar("website", "Webseite", existing.website, incoming.website)
        scalar("note", "Notiz", existing.note, incoming.note)
        scalar("address.street", "Straße", existing.address.street, incoming.address.street)
        scalar("address.zip", "PLZ", existing.address.zip, incoming.address.zip)
        scalar("address.city", "Ort", existing.address.city, incoming.address.city)
        scalar("address.country", "Land", existing.address.country, incoming.address.country)

        for phone in incoming.phones where !phone.number.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let normalized = DuplicateMatcher.normalizePhone(phone.number)
            let alreadyThere = existing.phones.contains { DuplicateMatcher.normalizePhone($0.number) == normalized }
            rows.append(MergeRow(
                id: "phone:" + normalized,
                label: "Telefon (\(phone.type.rawValue))",
                existingValue: alreadyThere ? phone.number : "",
                incomingValue: phone.number,
                approved: !alreadyThere
            ))
        }
        for email in incoming.emails where !email.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let normalized = DuplicateMatcher.normalizeEmail(email.address)
            let alreadyThere = existing.emails.contains { DuplicateMatcher.normalizeEmail($0.address) == normalized }
            rows.append(MergeRow(
                id: "email:" + normalized,
                label: "E-Mail (\(email.type.rawValue))",
                existingValue: alreadyThere ? email.address : "",
                incomingValue: email.address,
                approved: !alreadyThere
            ))
        }
        return rows
    }

    /// Wendet die Approve/Deny-Entscheidungen an. Der bestehende Kontakt bleibt
    /// identitätsstiftend (id/uid); genehmigte Text-Felder werden aus dem neuen
    /// Kontakt übernommen, genehmigte Telefon-/E-Mail-Einträge werden ergänzt
    /// (nie dupliziert).
    static func merge(existing: Contact, incoming: Contact, rows: [MergeRow]) -> Contact {
        var merged = existing
        merged.updatedAt = Date()

        for row in rows where row.approved {
            switch row.id {
            case "firstName": merged.firstName = incoming.firstName
            case "lastName": merged.lastName = incoming.lastName
            case "company": merged.company = incoming.company
            case "jobTitle": merged.jobTitle = incoming.jobTitle
            case "website": merged.website = incoming.website
            case "note": merged.note = incoming.note
            case "address.street": merged.address.street = incoming.address.street
            case "address.zip": merged.address.zip = incoming.address.zip
            case "address.city": merged.address.city = incoming.address.city
            case "address.country": merged.address.country = incoming.address.country
            default: break
            }
        }

        for row in rows where row.approved {
            if row.id.hasPrefix("phone:"),
               let phone = incoming.phones.first(where: { "phone:" + DuplicateMatcher.normalizePhone($0.number) == row.id }),
               !merged.phones.contains(where: { DuplicateMatcher.normalizePhone($0.number) == DuplicateMatcher.normalizePhone(phone.number) }) {
                merged.phones.append(phone)
            } else if row.id.hasPrefix("email:"),
                      let email = incoming.emails.first(where: { "email:" + DuplicateMatcher.normalizeEmail($0.address) == row.id }),
                      !merged.emails.contains(where: { DuplicateMatcher.normalizeEmail($0.address) == DuplicateMatcher.normalizeEmail(email.address) }) {
                merged.emails.append(email)
            }
        }

        return merged
    }
}
