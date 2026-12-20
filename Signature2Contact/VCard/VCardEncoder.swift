import Foundation

/// Encodes a Contact as a vCard 4.0 string (RFC 6350) with CRLF line endings.
enum VCardEncoder {
    static let crlf = "\r\n"

    /// vCard 4.0 ist UTF-8 (RFC 6350 §3.3) — ABER Apples vCard-Parser (iPhone Kontakte)
    /// liest TEXT-Werte OHNE `CHARSET`-Parameter als MacRoman („Straße“ → „Stra√üe“,
    /// Issue #10, live gegen contacts.icloud.com verifiziert: die gespeicherte vCard war
    /// byte-korrekt UTF-8, das iPhone zeigte trotzdem Mojibake). Deshalb hängt der Encoder
    /// an TEXT-Werte explizit `;CHARSET=UTF-8` — iCloud akzeptiert das bei vCard 4.0 und
    /// speichert es 1:1 (PUT 201, GET liefert die Parameter unverändert zurück).
    static let charsetUTF8 = ";CHARSET=UTF-8"

    static func encode(_ contact: Contact) -> String {
        var lines: [String] = [
            "BEGIN:VCARD",
            "VERSION:4.0"
        ]

        let fullName = "\(contact.firstName) \(contact.lastName)".trimmingCharacters(in: .whitespaces)
        lines.append("FN\(charsetUTF8):\(escape(fullName.isEmpty ? "Unbekannt" : fullName))")

        // N: family; given; additional; prefixes; suffixes
        lines.append("N\(charsetUTF8):\(escape(contact.lastName));\(escape(contact.firstName));;;")

        if !contact.company.isEmpty {
            lines.append("ORG\(charsetUTF8):\(escape(contact.company))")
        }
        if !contact.jobTitle.isEmpty {
            lines.append("TITLE\(charsetUTF8):\(escape(contact.jobTitle))")
        }

        for phone in contact.phones where !phone.number.isEmpty {
            lines.append("TEL;TYPE=\(telType(phone.type)):\(escape(phone.number))")
        }
        for email in contact.emails where !email.address.isEmpty {
            lines.append("EMAIL;TYPE=\(emailType(email.type)):\(escape(email.address))")
        }

        let address = contact.address
        if !address.street.isEmpty || !address.zip.isEmpty || !address.city.isEmpty || !address.country.isEmpty {
            // ADR: pobox; ext; street; locality; region; postal code; country
            let components = ["", "", address.street, address.city, "", address.zip, address.country]
            lines.append("ADR;TYPE=work\(charsetUTF8):\(components.map(escape).joined(separator: ";"))")
        }

        if !contact.website.isEmpty {
            lines.append("URL:\(escape(contact.website))")
        }
        if !contact.note.isEmpty {
            lines.append("NOTE\(charsetUTF8):\(escape(contact.note))")
        }

        lines.append("UID:urn:uuid:\(contact.id.uuidString.uppercased())")
        lines.append("REV:\(revFormatter.string(from: contact.updatedAt))")
        lines.append("END:VCARD")

        return lines.joined(separator: crlf) + crlf
    }

    /// vCard 4.0 ist UTF-8 (RFC 6350 §3.3) — dies ist die EINZIGE Stelle, an der
    /// eine vCard von String nach Data konvertiert wird (Issue #10: Umlaute
    /// „Straße“ → „Stra√üe“ = UTF-8-Bytes als MacRoman gelesen). Alle Exportpfade
    /// (.vcf-Datei, CardDAV-PUT) nutzen diese Funktion, damit nirgends eine
    /// andere Kodierung eingeschleust werden kann.
    static func encodeData(_ contact: Contact) -> Data {
        Data(encode(contact).utf8)
    }

    /// Escapes a TEXT value per RFC 6350 §3.4: backslash, semicolon, comma, newline.
    static func escape(_ value: String) -> String {
        var result = value
        result = result.replacingOccurrences(of: "\\", with: "\\\\")
        result = result.replacingOccurrences(of: ";", with: "\\;")
        result = result.replacingOccurrences(of: ",", with: "\\,")
        result = result.replacingOccurrences(of: "\r\n", with: "\\n")
        result = result.replacingOccurrences(of: "\r", with: "\\n")
        result = result.replacingOccurrences(of: "\n", with: "\\n")
        return result
    }

    private static func telType(_ type: PhoneType) -> String {
        switch type {
        case .mobile: return "cell,voice"
        case .work: return "work,voice"
        case .home: return "home,voice"
        case .other: return "voice"
        }
    }

    private static func emailType(_ type: EmailType) -> String {
        switch type {
        case .work: return "work"
        case .privateEmail: return "home"
        case .other: return "other"
        }
    }

    private static let revFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
}
