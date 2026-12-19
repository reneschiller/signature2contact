import Foundation

/// One resource (D:response) of a CardDAV multistatus answer.
struct CardDAVResource: Equatable {
    var href: String = ""
    var etag: String = ""
    var isAddressBook: Bool = false
    var addressData: String = ""
}

/// Result of parsing a PROPFIND/GET multistatus XML body.
struct CardDAVMultistatus: Equatable {
    /// href of D:current-user-principal (from the .well-known/carddav answer)
    var principalHref: String?
    /// hrefs of D:addressbook-home-set (from the principal PROPFIND)
    var homeSetHrefs: [String] = []
    /// all D:response entries
    var resources: [CardDAVResource] = []

    /// hrefs of the addressbook collections found in this answer
    var addressBookHrefs: [String] {
        resources.filter { $0.isAddressBook }.map { $0.href }
    }

    /// resources that carry a vCard payload (D:address-data) — the contacts
    var vCardResources: [CardDAVResource] {
        resources.filter { !$0.addressData.isEmpty }
    }

    /// vCard-Ressourcen einer Addressbook-Collection (href endet auf .vcf, die
    /// Collection selbst ist ausgeschlossen). Issue #7, v0.11.3: iCloud liefert
    /// address-data in PROPFIND-Antworten nicht (propstat 404) — die vCards müssen
    /// per GET auf die jeweilige href geladen werden.
    var contactResources: [CardDAVResource] {
        resources.filter { !$0.isAddressBook && $0.href.hasSuffix(".vcf") }
    }
}

/// Parses CardDAV multistatus XML with Foundation XMLParser.
/// Namespace-prefix agnostic: element names are compared by local name.
final class CardDAVMultistatusParser: NSObject, XMLParserDelegate {
    private(set) var result = CardDAVMultistatus()
    private var stack: [String] = []
    private var text = ""
    private var currentResource: CardDAVResource?
    private var inResourceType = false

    static func parse(_ data: Data) throws -> CardDAVMultistatus {
        let parser = XMLParser(data: data)
        let delegate = CardDAVMultistatusParser()
        parser.delegate = delegate
        guard parser.parse() else {
            throw CardDAVError.xml(parser.parserError?.localizedDescription ?? "unbekannter Parse-Fehler")
        }
        return delegate.result
    }

    private static func localName(_ elementName: String) -> String {
        if let colon = elementName.lastIndex(of: ":") {
            return String(elementName[elementName.index(after: colon)...]).lowercased()
        }
        return elementName.lowercased()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = Self.localName(elementName)
        stack.append(name)
        text = ""
        switch name {
        case "response":
            currentResource = CardDAVResource()
        case "resourcetype":
            inResourceType = true
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDString: Data) {
        if let string = String(data: CDString, encoding: .utf8) {
            text += string
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let name = Self.localName(elementName)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        switch name {
        case "href":
            if stack.contains("current-user-principal") {
                result.principalHref = trimmed
            } else if stack.contains("addressbook-home-set") {
                result.homeSetHrefs.append(trimmed)
            } else if currentResource?.href.isEmpty == true {
                currentResource?.href = trimmed
            }
        case "getetag":
            currentResource?.etag = trimmed
        case "address-data":
            currentResource?.addressData = text
        case "addressbook":
            if inResourceType {
                currentResource?.isAddressBook = true
            }
        case "response":
            if let resource = currentResource {
                result.resources.append(resource)
            }
            currentResource = nil
        default:
            break
        }
        if name == "resourcetype" {
            inResourceType = false
        }
        text = ""
        if !stack.isEmpty {
            stack.removeLast()
        }
    }
}
