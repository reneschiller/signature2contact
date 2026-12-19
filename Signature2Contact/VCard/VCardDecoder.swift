import Foundation

/// Simple vCard 4.0 parser: vCard string -> Contact. Handles unfolding
/// (RFC 6350 §3.1) and TEXT unescaping (§3.4). Unknown properties are ignored.
enum VCardDecoder {
    enum VCardError: Error, LocalizedError {
        case notAVCard
        case malformedLine(String)

        var errorDescription: String? {
            switch self {
            case .notAVCard:
                return "Kein vCard-Inhalt (BEGIN:VCARD fehlt)."
            case .malformedLine(let line):
                return "Ungültige vCard-Zeile: \(line)"
            }
        }
    }

    static func decode(_ vCard: String) throws -> Contact {
        // UTF-8-BOM am Anfang strippen (Issue #10: .vcf wird mit BOM geschrieben,
        // damit die Datei eindeutig als UTF-8 erkannt wird).
        var vCard = vCard
        if vCard.hasPrefix("\u{FEFF}") {
            vCard.removeFirst()
        }
        let unfolded = unfold(vCard)
        guard let first = unfolded.first, first.uppercased() == "BEGIN:VCARD" else {
            throw VCardError.notAVCard
        }

        var contact = Contact()
        var phones: [Phone] = []
        var emails: [Email] = []

        for line in unfolded {
            guard !line.isEmpty else { continue }
            guard let parsed = parseLine(line) else {
                throw VCardError.malformedLine(line)
            }
            switch parsed.name {
            case "BEGIN", "END", "VERSION":
                continue
            case "FN":
                break // N is authoritative for name parts; FN only used as fallback below
            case "N":
                let parts = splitStructured(parsed.value)
                if parts.count > 0 { contact.lastName = parts[0] }
                if parts.count > 1 { contact.firstName = parts[1] }
            case "ORG":
                let parts = splitStructured(parsed.value).filter { !$0.isEmpty }
                contact.company = parts.joined(separator: ", ")
            case "TITLE":
                contact.jobTitle = unescape(parsed.value)
            case "TEL":
                phones.append(Phone(type: phoneType(from: parsed.params), number: unescape(parsed.value)))
            case "EMAIL":
                emails.append(Email(type: emailType(from: parsed.params), address: unescape(parsed.value)))
            case "ADR":
                let parts = splitStructured(parsed.value)
                func component(_ index: Int) -> String {
                    index < parts.count ? parts[index] : ""
                }
                contact.address = PostalAddress(
                    street: component(2),
                    zip: component(5),
                    city: component(3),
                    country: component(6)
                )
            case "URL":
                contact.website = unescape(parsed.value)
            case "NOTE":
                contact.note = unescape(parsed.value)
            case "UID":
                let raw = unescape(parsed.value)
                let uuidString = raw.lowercased().hasPrefix("urn:uuid:")
                    ? String(raw.dropFirst("urn:uuid:".count))
                    : raw
                if let uuid = UUID(uuidString: uuidString) {
                    contact.id = uuid
                }
            case "REV":
                if let date = ISO8601DateFormatter().date(from: unescape(parsed.value)) {
                    contact.updatedAt = date
                }
            default:
                continue
            }
        }

        // Fallback: derive name parts from FN if N was missing
        if contact.firstName.isEmpty && contact.lastName.isEmpty {
            if let fnLine = unfolded.first(where: { $0.uppercased().hasPrefix("FN:") }),
               let parsed = parseLine(fnLine) {
                let fullName = unescape(parsed.value).trimmingCharacters(in: .whitespaces)
                let parts = fullName.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
                if let first = parts.first {
                    contact.firstName = String(first)
                    if parts.count > 1 { contact.lastName = String(parts[1]) }
                }
            }
        }

        contact.phones = phones
        contact.emails = emails
        return contact
    }

    /// Splits the raw content into logical lines, undoing folding:
    /// a line starting with SPACE/HTAB continues the previous line (RFC 6350 §3.1).
    private static func unfold(_ vCard: String) -> [String] {
        let rawLines = vCard
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
        var lines: [String] = []
        for raw in rawLines {
            if (raw.hasPrefix(" ") || raw.hasPrefix("\t")) && !lines.isEmpty {
                lines[lines.count - 1] += String(raw.dropFirst())
            } else {
                lines.append(raw)
            }
        }
        return lines
    }

    private struct ParsedLine {
        let name: String
        let params: [String: [String]]
        let value: String
    }

    /// Splits "NAME;PARAM=VALUE;...:value" — the first ':' outside quoted
    /// parameter values separates the value part.
    private static func parseLine(_ line: String) -> ParsedLine? {
        var inQuotes = false
        var colonIndex: String.Index?
        for index in line.indices {
            let char = line[index]
            if char == "\"" { inQuotes.toggle() }
            else if char == ":" && !inQuotes {
                colonIndex = index
                break
            }
        }
        guard let colon = colonIndex else { return nil }

        let head = String(line[..<colon])
        let value = String(line[line.index(after: colon)...])

        let segments = splitUnquoted(head, separator: ";")
        guard let name = segments.first, !name.isEmpty else { return nil }

        var params: [String: [String]] = [:]
        for segment in segments.dropFirst() {
            let kv = splitUnquoted(segment, separator: "=")
            guard kv.count == 2 else { continue }
            let key = kv[0].uppercased()
            let values = splitUnquoted(kv[1], separator: ",").map { $0.replacingOccurrences(of: "\"", with: "") }
            params[key] = values
        }

        return ParsedLine(name: name.uppercased(), params: params, value: value)
    }

    /// Splits a string at a separator, ignoring separators inside double quotes
    /// and escaped (backslash-prefixed) separators.
    private static func splitUnquoted(_ string: String, separator: Character) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false
        var escaped = false
        for char in string {
            if escaped {
                current.append(char)
                escaped = false
            } else if char == "\\" {
                current.append(char)
                escaped = true
            } else if char == "\"" {
                current.append(char)
                inQuotes.toggle()
            } else if char == separator && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        result.append(current)
        return result
    }

    /// Splits a structured value (N, ADR, ORG) at unescaped ';' and unescapes each component.
    private static func splitStructured(_ value: String) -> [String] {
        splitUnquoted(value, separator: ";").map(unescape)
    }

    /// Unescapes a TEXT value per RFC 6350 §3.4.
    static func unescape(_ value: String) -> String {
        var result = ""
        var escaped = false
        for char in value {
            if escaped {
                switch char {
                case "n", "N": result.append("\n")
                case "\\": result.append("\\")
                case ";": result.append(";")
                case ",": result.append(",")
                default: result.append(char)
                }
                escaped = false
            } else if char == "\\" {
                escaped = true
            } else {
                result.append(char)
            }
        }
        if escaped { result.append("\\") }
        return result
    }

    private static func phoneType(from params: [String: [String]]) -> PhoneType {
        let types = (params["TYPE"] ?? []).map { $0.lowercased() }
        if types.contains("cell") { return .mobile }
        if types.contains("work") { return .work }
        if types.contains("home") { return .home }
        return .other
    }

    private static func emailType(from params: [String: [String]]) -> EmailType {
        let types = (params["TYPE"] ?? []).map { $0.lowercased() }
        if types.contains("work") { return .work }
        if types.contains("home") { return .privateEmail }
        return .other
    }
}
