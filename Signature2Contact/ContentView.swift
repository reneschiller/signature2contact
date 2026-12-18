import SwiftUI

struct ContentView: View {
    private let keychainService = "Signature2Contact"

    @State private var signatureText: String = ""
    @State private var statusMessage: String = ""
    @State private var isBusy: Bool = false
    @State private var parsedContact: Contact?

    @Environment(\.openSettings) private var openSettings

    private var hasApiKey: Bool {
        (try? KeychainManager.load(service: keychainService, account: "apiKey.\(AppSettings.selectedProvider.rawValue)")) != nil
    }

    var body: some View {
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
                .frame(minHeight: 180)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.4)))

            HStack {
                Button("Signatur parsen") {
                    Task { await parseSignature() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBusy || signatureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !hasApiKey)

                if isBusy { ProgressView() }
                Spacer()
            }

            if !hasApiKey {
                HStack {
                    Text("Kein API-Key für \(AppSettings.selectedProvider.rawValue) hinterlegt.")
                        .foregroundStyle(.orange)
                    Button("Einstellungen öffnen") { openSettings() }
                }
            }

            if let contact = parsedContact {
                ContactPreviewView(contact: contact)
            }

            if !statusMessage.isEmpty {
                Text(statusMessage)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            Spacer()
        }
        .padding()
        .frame(minWidth: 600, minHeight: 520)
    }

    private func parseSignature() async {
        isBusy = true
        statusMessage = "KI-Parsing folgt in MVP-Schritt 2."
        // TODO(MVP-2): AIParser.parse(...) -> parsedContact = ...
        isBusy = false
    }
}

struct ContactPreviewView: View {
    let contact: Contact

    var body: some View {
        GroupBox("Erkannter Kontakt") {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(contact.firstName) \(contact.lastName)".trimmingCharacters(in: .whitespaces))
                    .font(.headline)
                if !contact.company.isEmpty { Text(contact.company) }
                if !contact.jobTitle.isEmpty { Text(contact.jobTitle).foregroundStyle(.secondary) }
                ForEach(contact.phones) { phone in
                    Text("Tel: \(phone.number) (\(phone.type.rawValue))")
                }
                ForEach(contact.emails) { email in
                    Text("E-Mail: \(email.address) (\(email.type.rawValue))")
                }
                if !contact.website.isEmpty { Text("Web: \(contact.website)") }
            }
        }
    }
}

#Preview {
    ContentView()
}
