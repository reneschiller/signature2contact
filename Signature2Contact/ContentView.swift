import SwiftUI

struct ContentView: View {
    private let keychainService = "Signature2Contact"

    @State private var provider: AIProvider = .mistral
    @State private var apiKey: String = ""
    @State private var signatureText: String = ""
    @State private var statusMessage: String = ""
    @State private var isBusy: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Signature2Contact")
                .font(.largeTitle)
                .bold()

            Text("E-Mail-Signatur einfügen — die KI macht daraus einen strukturierten Kontakt.")
                .foregroundStyle(.secondary)

            Picker("KI-Provider", selection: $provider) {
                ForEach(AIProvider.allCases) { p in
                    Text(p.rawValue).tag(p)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: provider) { _, _ in loadKey() }

            SecureField("API-Key für \(provider.rawValue)", text: $apiKey)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("Key in Keychain speichern") { saveKey() }
                Button("Key löschen") { deleteKey() }
                Spacer()
            }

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
                .disabled(isBusy || apiKey.isEmpty || signatureText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                if isBusy { ProgressView() }
                Spacer()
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
        .onAppear { loadKey() }
    }

    private func accountName(for provider: AIProvider) -> String {
        "apiKey.\(provider.rawValue)"
    }

    private func loadKey() {
        do {
            apiKey = try KeychainManager.load(service: keychainService, account: accountName(for: provider))
            statusMessage = ""
        } catch {
            apiKey = ""
        }
    }

    private func saveKey() {
        guard !apiKey.isEmpty else {
            statusMessage = "Bitte zuerst einen API-Key eingeben."
            return
        }
        do {
            try KeychainManager.save(service: keychainService, account: accountName(for: provider), secret: apiKey)
            statusMessage = "API-Key für \(provider.rawValue) wurde in der Keychain gespeichert."
        } catch {
            statusMessage = "Fehler beim Speichern: \(error.localizedDescription)"
        }
    }

    private func deleteKey() {
        do {
            try KeychainManager.delete(service: keychainService, account: accountName(for: provider))
            apiKey = ""
            statusMessage = "API-Key für \(provider.rawValue) wurde gelöscht."
        } catch {
            statusMessage = "Fehler beim Löschen: \(error.localizedDescription)"
        }
    }

    private func parseSignature() async {
        isBusy = true
        statusMessage = "KI-Parsing folgt in MVP-Schritt 2."
        // TODO(MVP-2): AIParser.parse(signature: signatureText, provider: provider, apiKey: apiKey)
        isBusy = false
    }
}

#Preview {
    ContentView()
}
