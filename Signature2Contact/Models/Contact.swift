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
}

struct Email: Codable, Identifiable, Equatable {
    var id = UUID()
    var type: EmailType
    var address: String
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
}
