import Foundation

/// DTO, das exakt dem JSON-Schema der KI entspricht (ohne id/dates/source).
struct ParsedContact: Codable {
    var firstName: String = ""
    var lastName: String = ""
    var company: String = ""
    var jobTitle: String = ""
    var phones: [Phone] = []
    var emails: [Email] = []
    var address: PostalAddress = PostalAddress()
    var website: String = ""
    var note: String = ""

    func toContact(sourceSignature: String) -> Contact {
        Contact(
            firstName: firstName,
            lastName: lastName,
            company: company,
            jobTitle: jobTitle,
            phones: phones,
            emails: emails,
            address: address,
            website: website,
            note: note,
            sourceSignature: sourceSignature
        )
    }
}
