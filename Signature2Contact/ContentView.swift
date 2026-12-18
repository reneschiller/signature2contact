import SwiftUI

struct ContentView: View {
    private let keychainService = "Signature2Contact"

    @State private var signatureText: String = ""
    @State private var statusMessage: String = ""
    @State private var isBusy: Bool = false
    @State private var contact: Contact = Contact()
    @State private var hasContact: Bool = false
    @State private var mergeMatch: DuplicateMatch?
    @State private var mergeRows: [MergeRow] = []
    @State private var alertMessage: String?
    @State private var history: [ExportHistoryEntry] = ExportHistory.load()

    @Environment(\.openSettings) private var openSettings

    private var hasApiKey: Bool {
        (try? KeychainManager.load(service: keychainService, account: "apiKey.\(AppSettings.selectedProvider.rawValue)")) != nil
    }

    private var hasICloudCredentials: Bool {
        (try? KeychainManager.load(service: keychainService, account: "icloud.appleId")) != nil
            && (try? KeychainManager.load(service: keychainService, account: "icloud.appPassword")) != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Signature2Contact")
                        .font(.largeTitle)
                        .bold()
                    Spacer()
                    Button("Einstellungen …") {
                        openSettings()
                    }
                }

                Text("E-Mail-Signatur einfügen — die KI macht daraus einen strukturierten Kontakt.")
                    .foregroundStyle(.secondary)

                Text("Signatur").font(.headline)
                TextEditor(text: $signatureText)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 160)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.4)))

                HStack {
                    Button("Signatur parsen") {
                        Task { await parseSignature() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isBusy || signatureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !hasApiKey)

                    Button("Als .vcf exportieren") {
                        exportVCard()
                    }
                    .disabled(!hasContact || isBusy)

                    Button("In iCloud speichern") {
                        Task { await saveToICloud() }
                    }
                    .disabled(!hasContact || isBusy || !hasICloudCredentials)

                    Button("Kontakt verwerfen", role: .destructive) {
                        discardContact()
                    }
                    .disabled(!hasContact || isBusy)

                    if isBusy { ProgressView() }
                    Spacer()
                }

                if hasContact && !hasICloudCredentials {
                    HStack {
                        Text("Keine iCloud-Zugangsdaten hinterlegt.")
                            .foregroundStyle(.orange)
                        Button("Einstellungen öffnen") { openSettings() }
                    }
                }

                if !hasApiKey {
                    HStack {
                        Text("Kein API-Key für \(AppSettings.selectedProvider.rawValue) hinterlegt.")
                            .foregroundStyle(.orange)
                        Button("Einstellungen öffnen") { openSettings() }
                    }
                }

                if hasContact {
                    ContactEditorView(contact: $contact)
                }

                DisclosureGroup("Verlauf") {
                    if history.isEmpty {
                        Text("Noch keine Exporte.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(history) { entry in
                            HistoryRow(entry: entry)
                        }
                    }
                }

                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
            .padding()
        }
        .frame(minWidth: 600, minHeight: 520)
        .onAppear { refreshHistory() }
        .sheet(item: $mergeMatch) { match in
            MergeView(
                existing: match.contact,
                incoming: contact,
                rows: $mergeRows,
                onAccept: { acceptMerge() },
                onCancel: {
                    mergeMatch = nil
                    statusMessage = "Zusammenführen abgebrochen — nichts in iCloud geändert."
                }
            )
        }
        .alert("Fehler",
               isPresented: Binding(get: { alertMessage != nil }, set: { if !$0 { alertMessage = nil } })) {
            Button("OK") { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "")
        }
    }

    /// Zentrale Fehlerbehandlung (Spec §11 Punkt 6): deutsche Meldung in
    /// Statuszeile UND als Alert.
    private func handleError(_ error: Error) {
        let message = ErrorMessages.describe(error)
        statusMessage = "Fehler: \(message)"
        alertMessage = message
    }

    private func refreshHistory() {
        history = ExportHistory.load()
    }

    /// "Kontakt verwerfen": erkannten Kontakt zurücksetzen.
    private func discardContact() {
        contact = Contact()
        hasContact = false
        mergeMatch = nil
        statusMessage = "Kontakt verworfen."
    }

    private func parseSignature() async {
        isBusy = true
        statusMessage = ""
        defer { isBusy = false }

        let provider = AppSettings.selectedProvider
        guard let apiKey = try? KeychainManager.load(service: keychainService, account: "apiKey.\(provider.rawValue)") else {
            statusMessage = "Kein API-Key für \(provider.rawValue) hinterlegt — bitte in den Einstellungen speichern."
            return
        }

        do {
            let parsed = try await AIParser.parse(signature: signatureText, provider: provider, apiKey: apiKey)
            contact = parsed
            hasContact = true
            statusMessage = "Kontakt erkannt: \(parsed.firstName) \(parsed.lastName)".trimmingCharacters(in: .whitespaces)
        } catch {
            handleError(error)
        }
    }

    private func exportVCard() {
        let vCard = VCardEncoder.encode(contact)
        switch VCardFileWriter.save(vCard: vCard, for: contact) {
        case .saved(let url):
            ExportHistory.record(contact: contact, destination: .vcf, target: url.path, success: true)
            refreshHistory()
            statusMessage = "vCard exportiert: \(url.path)"
        case .cancelled:
            statusMessage = "Export abgebrochen."
        case .failed(let error):
            ExportHistory.record(contact: contact, destination: .vcf, target: "", success: false,
                                 errorMessage: ErrorMessages.describe(error))
            refreshHistory()
            handleError(error)
        }
    }

    private func makeICloudClient() -> CardDAVClient? {
        guard let appleId = try? KeychainManager.load(service: keychainService, account: "icloud.appleId"),
              let appPassword = try? KeychainManager.load(service: keychainService, account: "icloud.appPassword") else {
            return nil
        }
        return CardDAVClient(appleId: appleId, appPassword: appPassword)
    }

    private func saveToICloud() async {
        isBusy = true
        statusMessage = ""
        defer { isBusy = false }

        guard let client = makeICloudClient() else {
            statusMessage = "Keine iCloud-Zugangsdaten hinterlegt — bitte in den Einstellungen speichern."
            return
        }

        do {
            // Duplikat? -> Merge-Vorschau als Sheet; sonst direkt neu anlegen (Spec §8 Punkt 6).
            switch try await client.resolveUploadTarget(for: contact) {
            case .new(let addressBook):
                let href = try await client.createNew(contact: contact, addressBook: addressBook)
                ExportHistory.record(contact: contact, destination: .icloud, target: href, success: true)
                refreshHistory()
                signatureText = "" // Komfort: Signaturfeld nach erfolgreichem Upload leeren
                statusMessage = "In iCloud gespeichert: \(href)"
            case .duplicate(let match):
                mergeRows = ContactMerger.makeRows(existing: match.contact, incoming: contact)
                mergeMatch = match
            }
        } catch {
            ExportHistory.record(contact: contact, destination: .icloud, target: "", success: false,
                                 errorMessage: ErrorMessages.describe(error))
            refreshHistory()
            handleError(error)
        }
    }

    /// "Übernehmen & speichern" im Merge-Dialog: gemergten Kontakt bauen und
    /// per PUT mit If-Match auf die bestehende vCard aktualisieren.
    private func acceptMerge() {
        guard let match = mergeMatch else { return }
        let merged = ContactMerger.merge(existing: match.contact, incoming: contact, rows: mergeRows)
        mergeMatch = nil
        Task { await uploadMerged(match: match, merged: merged) }
    }

    private func uploadMerged(match: DuplicateMatch, merged: Contact) async {
        isBusy = true
        statusMessage = ""
        defer { isBusy = false }

        guard let client = makeICloudClient() else {
            statusMessage = "Keine iCloud-Zugangsdaten hinterlegt — bitte in den Einstellungen speichern."
            return
        }

        do {
            let href = try await client.updateExisting(href: match.href, etag: match.etag, contact: merged)
            contact = merged
            ExportHistory.record(contact: merged, destination: .icloud, target: href, success: true)
            refreshHistory()
            signatureText = "" // Komfort: Signaturfeld nach erfolgreichem Upload leeren
            statusMessage = "Duplikat zusammengeführt und in iCloud aktualisiert: \(href)"
        } catch {
            ExportHistory.record(contact: merged, destination: .icloud, target: match.href, success: false,
                                 errorMessage: ErrorMessages.describe(error))
            refreshHistory()
            handleError(error)
        }
    }
}

/// Eine Zeile im Verlauf (DisclosureGroup "Verlauf").
struct HistoryRow: View {
    let entry: ExportHistoryEntry

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: entry.success ? "checkmark.circle" : "exclamationmark.triangle")
                .foregroundStyle(entry.success ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.contactName) → \(entry.destination.rawValue)")
                Text(entry.success ? entry.target : (entry.errorMessage ?? entry.target))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text(entry.date, style: .date)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(entry.date, style: .time)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct ContactEditorView: View {
    @Binding var contact: Contact

    var body: some View {
        GroupBox("Erkannter Kontakt (editierbar)") {
            Form {
                TextField("Vorname", text: $contact.firstName)
                TextField("Nachname", text: $contact.lastName)
                TextField("Firma", text: $contact.company)
                TextField("Position", text: $contact.jobTitle)
                TextField("Webseite", text: $contact.website)

                Section("Telefon") {
                    ForEach($contact.phones) { $phone in
                        HStack {
                            Picker("Typ", selection: $phone.type) {
                                ForEach(PhoneType.allCases) { t in
                                    Text(t.rawValue).tag(t)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 140)
                            TextField("Nummer", text: $phone.number)
                            Button(role: .destructive) {
                                contact.phones.removeAll { $0.id == $phone.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button("Telefon hinzufügen") {
                        contact.phones.append(Phone(type: .work, number: ""))
                    }
                }

                Section("E-Mail") {
                    ForEach($contact.emails) { $email in
                        HStack {
                            Picker("Typ", selection: $email.type) {
                                ForEach(EmailType.allCases) { t in
                                    Text(t.rawValue).tag(t)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 140)
                            TextField("Adresse", text: $email.address)
                            Button(role: .destructive) {
                                contact.emails.removeAll { $0.id == $email.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button("E-Mail hinzufügen") {
                        contact.emails.append(Email(type: .work, address: ""))
                    }
                }

                Section("Adresse") {
                    TextField("Straße", text: $contact.address.street)
                    TextField("PLZ", text: $contact.address.zip)
                    TextField("Ort", text: $contact.address.city)
                    TextField("Land", text: $contact.address.country)
                }
            }
            .formStyle(.grouped)
        }
    }
}

#Preview {
    ContentView()
}
