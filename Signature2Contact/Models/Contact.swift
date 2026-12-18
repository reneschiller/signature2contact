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

    enum CodingKeys: String, CodingKey { case id, type, number }

    init(id: UUID = UUID(), type: PhoneType, number: String) {
        self.id = id
        self.type = type
        self.number = number
    }

    /// `id` ist beim Decoding optional (KI-/vCard-JSON enthält keine id) — v0.8.3.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        type = try c.decode(PhoneType.self, forKey: .type)
        number = try c.decode(String.self, forKey: .number)
    }

    /// Fachlicher Vergleich (ohne id): ein vCard-Roundtrip vergibt neue UUIDs.
    static func == (lhs: Phone, rhs: Phone) -> Bool {
        lhs.type == rhs.type && lhs.number == rhs.number
    }
}

struct Email: Codable, Identifiable, Equatable {
    var id = UUID()
    var type: EmailType
    var address: String

    enum CodingKeys: String, CodingKey { case id, type, address }

    init(id: UUID = UUID(), type: EmailType, address: String) {
        self.id = id
        self.type = type
        self.address = address
    }

    /// `id` ist beim Decoding optional (KI-/vCard-JSON enthält keine id) — v0.8.3.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        type = try c.decode(EmailType.self, forKey: .type)
        address = try c.decode(String.self, forKey: .address)
    }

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

    enum CodingKeys: String, CodingKey {
        case id, firstName, lastName, company, jobTitle, phones, emails
        case address, website, note, sourceSignature, createdAt, updatedAt
    }

    init(id: UUID = UUID(), firstName: String = "", lastName: String = "", company: String = "", jobTitle: String = "", phones: [Phone] = [], emails: [Email] = [], address: PostalAddress = PostalAddress(), website: String = "", note: String = "", sourceSignature: String = "", createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.firstName = firstName
        self.lastName = lastName
        self.company = company
        self.jobTitle = jobTitle
        self.phones = phones
        self.emails = emails
        self.address = address
        self.website = website
        self.note = note
        self.sourceSignature = sourceSignature
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// Beim Decoding sind id/createdAt/updatedAt und alle Default-Felder optional
    /// (KI-JSON enthält z. B. keine id) — v0.8.3.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        firstName = try c.decodeIfPresent(String.self, forKey: .firstName) ?? ""
        lastName = try c.decodeIfPresent(String.self, forKey: .lastName) ?? ""
        company = try c.decodeIfPresent(String.self, forKey: .company) ?? ""
        jobTitle = try c.decodeIfPresent(String.self, forKey: .jobTitle) ?? ""
        phones = try c.decodeIfPresent([Phone].self, forKey: .phones) ?? []
        emails = try c.decodeIfPresent([Email].self, forKey: .emails) ?? []
        address = try c.decodeIfPresent(PostalAddress.self, forKey: .address) ?? PostalAddress()
        website = try c.decodeIfPresent(String.self, forKey: .website) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        sourceSignature = try c.decodeIfPresent(String.self, forKey: .sourceSignature) ?? ""
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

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
