import SwiftUI

struct SettingsView: View {
    private let keychainService = "Signature2Contact"

    @State private var provider: AIProvider = AppSettings.selectedProvider
    @State private var apiKey: String = ""
    @State private var appleId: String = ""
    @State private var appPassword: String = ""
    @State private var statusMessage: String = ""

    var body: some View {
        Form {
            Section("KI-Provider") {
                Picker("Provider", selection: $provider) {
                    ForEach(AIProvider.allCases) { p in
                        Text(p.rawValue).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: provider) { _, newValue in
                    AppSettings.selectedProvider = newValue
                    loadKey()
                }
            }

            Section("API-Key") {
                SecureField("API-Key für \(provider.rawValue)", text: $apiKey)
                HStack {
                    Button("In Keychain speichern") { saveKey() }
                    Button("Key löschen") { deleteKey() }
                }
                Text("Der Key wird nur in der macOS-Keychain gespeichert, nie im Klartext in der App.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("iCloud") {
                TextField("Apple-ID (E-Mail)", text: $appleId)
                SecureField("App-spezifisches Passwort", text: $appPassword)
                HStack {
                    Button("In Keychain speichern") { saveICloudCredentials() }
                    Button("Zugangsdaten löschen") { deleteICloudCredentials() }
                }
                Text("Apple-ID + app-spezifisches Passwort (appleid.apple.com → App-spezifische Passwörter) für den CardDAV-Upload nach contacts.icloud.com. Wird nur in der macOS-Keychain gespeichert, nie im Klartext in der App.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if !statusMessage.isEmpty {
                Section {
                    Text(statusMessage).foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 480)
        .onAppear {
            loadKey()
            loadICloudCredentials()
        }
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

    private func loadICloudCredentials() {
        appleId = (try? KeychainManager.load(service: keychainService, account: "icloud.appleId")) ?? ""
        appPassword = (try? KeychainManager.load(service: keychainService, account: "icloud.appPassword")) ?? ""
    }

    private func saveICloudCredentials() {
        guard !appleId.isEmpty, !appPassword.isEmpty else {
            statusMessage = "Bitte Apple-ID und app-spezifisches Passwort eingeben."
            return
        }
        do {
            try KeychainManager.save(service: keychainService, account: "icloud.appleId", secret: appleId)
            try KeychainManager.save(service: keychainService, account: "icloud.appPassword", secret: appPassword)
            statusMessage = "iCloud-Zugangsdaten wurden in der Keychain gespeichert."
        } catch {
            statusMessage = "Fehler beim Speichern: \(error.localizedDescription)"
        }
    }

    private func deleteICloudCredentials() {
        do {
            try KeychainManager.delete(service: keychainService, account: "icloud.appleId")
            try KeychainManager.delete(service: keychainService, account: "icloud.appPassword")
            appleId = ""
            appPassword = ""
            statusMessage = "iCloud-Zugangsdaten wurden gelöscht."
        } catch {
            statusMessage = "Fehler beim Löschen: \(error.localizedDescription)"
        }
    }
}

#Preview {
    SettingsView()
}
