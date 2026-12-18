import Foundation

enum PhoneType: String, Codable, CaseIterable, Identifiable {
    case mobile = "mobil"
    case work = "geschäftlich"
    case home = "privat"
    case other = "sonstige"

    var id: String { rawValue }
}

enum EmailType: String, Codable, CaseIterable, Identifiable {
    case work = "geschäftlich"
    case privateEmail = "privat"
    case other = "sonstige"

    var id: String { rawValue }
}

struct Phone: Codable, Identifiable, Equatable {
    var id = UUID()
    var type: PhoneType
    var number: String

    /// Fachlicher Vergleich (ohne id): ein vCard-Roundtrip vergibt neue UUIDs.
    static func == (lhs: Phone, rhs: Phone) -> Bool {
        lhs.type == rhs.type && lhs.number == rhs.number
    }
}

struct Email: Codable, Identifiable, Equatable {
    var id = UUID()
    var type: EmailType
    var address: String

    /// Fachlicher Vergleich (ohne id): ein vCard-Roundtrip vergibt neue UUIDs.
    static func == (lhs: Email, rhs: Email) -> Bool {
        lhs.type == rhs.type && lhs.address == rhs.address
    }
}

struct PostalAddress: Codable, Equatable {
    var street: String = ""
    var zip: String = ""
    var city: String = ""
    var country: String = ""
}

struct Contact: Codable, Identifiable, Equatable {
    var id = UUID()
    var firstName: String = ""
    var lastName: String = ""
    var company: String = ""
    var jobTitle: String = ""
    var phones: [Phone] = []
    var emails: [Email] = []
    var address: PostalAddress = PostalAddress()
    var website: String = ""
    var note: String = ""
    var sourceSignature: String = ""
    var createdAt = Date()
    var updatedAt = Date()

    /// Fachlicher Vergleich ohne id/createdAt/updatedAt/sourceSignature:
    /// zwei Kontakte sind gleich, wenn ihre fachlichen Inhalte gleich sind
    /// (z. B. nach einem vCard-Roundtrip, das id und Timestamps neu vergibt).
    static func == (lhs: Contact, rhs: Contact) -> Bool {
        lhs.firstName == rhs.firstName
            && lhs.lastName == rhs.lastName
            && lhs.company == rhs.company
            && lhs.jobTitle == rhs.jobTitle
            && lhs.phones == rhs.phones
            && lhs.emails == rhs.emails
            && lhs.address == rhs.address
            && lhs.website == rhs.website
            && lhs.note == rhs.note
    }
}
