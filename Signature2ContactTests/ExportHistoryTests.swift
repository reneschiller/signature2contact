import XCTest
@testable import Signature2Contact

final class ExportHistoryTests: XCTestCase {

    private let suiteName = "ExportHistoryTests.suite"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        ExportHistory.clear(defaults)
    }

    override func tearDown() {
        defaults?.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private func makeEntry(name: String, destination: ExportDestination = .icloud, success: Bool = true) -> ExportHistoryEntry {
        ExportHistoryEntry(
            id: UUID(),
            date: Date(),
            contactName: name,
            destination: destination,
            target: "/pfad/\(name).vcf",
            success: success,
            errorMessage: success ? nil : "Fehler"
        )
    }

    // MARK: - Codable encode/decode

    func testEntryCodableRoundTrip() throws {
        let entry = makeEntry(name: "Max Mustermann", destination: .vcf, success: false)
        let data = try JSONEncoder().encode(entry)
        let decoded = try JSONDecoder().decode(ExportHistoryEntry.self, from: data)
        XCTAssertEqual(decoded, entry)
    }

    func testListCodableRoundTrip() throws {
        let entries = [makeEntry(name: "A"), makeEntry(name: "B", destination: .vcf)]
        let data = try JSONEncoder().encode(entries)
        let decoded = try JSONDecoder().decode([ExportHistoryEntry].self, from: data)
        XCTAssertEqual(decoded, entries)
    }

    // MARK: - Speichern/Laden

    func testLoadReturnsEmptyWhenNothingStored() {
        XCTAssertTrue(ExportHistory.load(from: defaults).isEmpty)
    }

    func testRecordAndLoad() {
        let entry = makeEntry(name: "Max Mustermann")
        ExportHistory.record(entry, into: defaults)
        XCTAssertEqual(ExportHistory.load(from: defaults), [entry])
    }

    func testNewestEntryComesFirst() {
        let first = makeEntry(name: "Alt")
        let second = makeEntry(name: "Neu")
        ExportHistory.record(first, into: defaults)
        ExportHistory.record(second, into: defaults)
        let loaded = ExportHistory.load(from: defaults)
        XCTAssertEqual(loaded.map(\.contactName), ["Neu", "Alt"])
    }

    func testHistoryIsCappedAtMaxEntries() {
        for i in 0..<(ExportHistory.maxEntries + 5) {
            ExportHistory.record(makeEntry(name: "Kontakt \(i)"), into: defaults)
        }
        let loaded = ExportHistory.load(from: defaults)
        XCTAssertEqual(loaded.count, ExportHistory.maxEntries, "Cap auf ~20 Einträge")
        XCTAssertEqual(loaded.first?.contactName, "Kontakt \(ExportHistory.maxEntries + 4)", "neuester Eintrag zuerst")
        XCTAssertEqual(loaded.last?.contactName, "Kontakt 5", "älteste 5 Einträge sind abgeschnitten")
    }

    func testClear() {
        ExportHistory.record(makeEntry(name: "X"), into: defaults)
        ExportHistory.clear(defaults)
        XCTAssertTrue(ExportHistory.load(from: defaults).isEmpty)
    }

    // MARK: - Convenience + Name

    func testRecordConvenienceUsesContactNameAndDestination() {
        let contact = Contact(firstName: "Erika", lastName: "Mustermann")
        ExportHistory.record(contact: contact, destination: .vcf, target: "/tmp/e.vcf", success: true, into: defaults)
        let loaded = ExportHistory.load(from: defaults)
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded[0].contactName, "Erika Mustermann")
        XCTAssertEqual(loaded[0].destination, .vcf)
        XCTAssertEqual(loaded[0].target, "/tmp/e.vcf")
        XCTAssertTrue(loaded[0].success)
        XCTAssertNil(loaded[0].errorMessage)
    }

    func testNameFallbackForEmptyContact() {
        XCTAssertEqual(ExportHistory.name(of: Contact()), "Unbekannter Kontakt")
        XCTAssertEqual(ExportHistory.name(of: Contact(firstName: "Max")), "Max")
    }
}
