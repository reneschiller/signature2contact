import SwiftUI
import Sparkle

struct SettingsView: View {
    /// Echter Sparkle-Updater (Issue #6) — wird vom App-Delegate/Controller durchgereicht.
    let updater: SPUUpdater

    private let keychainService = "Signature2Contact"

    @State private var provider: AIProvider = AppSettings.selectedProvider
    @State private var apiKey: String = ""
    @State private var appleId: String = ""
    @State private var appPassword: String = ""
    @State private var statusMessage: String = ""

    // Verbindungstests (Issue #2): Status + laufender Test pro Dienst.
    @State private var aiStatuses: [AIProvider: ConnectionStatus] = [:]
    @State private var testingProviders: Set<AIProvider> = []
    @State private var icloudStatus: ConnectionStatus = .notTested
    @State private var testingICloud: Bool = false

    // Issue #8: neueste Version aus dem signierten Appcast (Settings → Updates).
    @State private var latestRelease: AppcastParser.Release?
    @State private var loadingLatestRelease: Bool = false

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

            Section("Verbindungstest KI") {
                ForEach(AIProvider.allCases) { p in
                    HStack {
                        Text(p.rawValue)
                        Spacer()
                        if testingProviders.contains(p) {
                            ProgressView()
                                .controlSize(.small)
                        }
                        ConnectionStatusIndicator(status: aiStatuses[p] ?? .notTested, service: .ai)
                        Button("Verbindung testen") {
                            Task { await testAIConnection(provider: p) }
                        }
                        .disabled(testingProviders.contains(p))
                    }
                }
                Text("Testet den gespeicherten API-Key mit einem einfachen GET /v1/models beim jeweiligen Anbieter.")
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
                HStack {
                    Button("Verbindung testen") {
                        Task { await testICloudConnection() }
                    }
                    .disabled(testingICloud)
                    if testingICloud {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Spacer()
                    ConnectionStatusIndicator(status: icloudStatus, service: .iCloud)
                }
                Text("Apple-ID + app-spezifisches Passwort (appleid.apple.com → App-spezifische Passwörter) für den CardDAV-Upload nach contacts.icloud.com. Wird nur in der macOS-Keychain gespeichert, nie im Klartext in der App.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            // Issue #6 (Sparkle-Updates): Toggles direkt an den echten SPUUpdater gebunden.
            // Issue #8: aktuelle + neueste Version anzeigen (neueste aus dem Appcast).
            Section("Updates") {
                LabeledContent("Aktuelle Version") {
                    Text(AppInfo.versionLabel)
                }
                LabeledContent("Neue Version") {
                    if latestRelease == nil && loadingLatestRelease {
                        ProgressView().controlSize(.small)
                    } else if let latestRelease {
                        HStack(spacing: 6) {
                            Text(latestRelease.label)
                            Text(latestRelease.isNewerThanCurrent ? "Update verfügbar" : "aktuell")
                                .font(.footnote)
                                .foregroundStyle(latestRelease.isNewerThanCurrent ? .orange : .secondary)
                        }
                    } else {
                        Text("unbekannt")
                            .foregroundStyle(.secondary)
                    }
                }
                Toggle("Automatisch nach Updates suchen", isOn: Binding(
                    get: { updater.automaticallyChecksForUpdates },
                    set: { updater.automaticallyChecksForUpdates = $0 }
                ))
                Toggle("Updates automatisch installieren", isOn: Binding(
                    get: { updater.automaticallyDownloadsUpdates },
                    set: { updater.automaticallyDownloadsUpdates = $0 }
                ))
                Button("Jetzt nach Updates suchen") {
                    updater.checkForUpdates()
                    Task { await loadLatestRelease() }
                }
                Text("Die App prüft signierte Updates (Sparkle/Appcast) und installiert sie automatisch. Manuelle Installation über das Release-Zip + Install-Update.command bleibt möglich.")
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
            Task { await loadLatestRelease() }
            // Issue #8: Settings-Fenster-Titel um die Version ergänzen.
            if let window = NSApp.windows.first(where: { $0.title.localizedCaseInsensitiveContains("Settings") }) {
                window.title = "Einstellungen — \(AppInfo.windowTitle)"
            }
        }
    }

    /// Issue #8: neueste Version aus dem signierten Appcast (SUFeedURL) laden.
    private func loadLatestRelease() async {
        loadingLatestRelease = true
        defer { loadingLatestRelease = false }
        latestRelease = await UpdateFeed.fetchLatestRelease()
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
            aiStatuses[provider] = .notTested
            statusMessage = "API-Key für \(provider.rawValue) wurde gelöscht."
        } catch {
            statusMessage = "Fehler beim Löschen: \(error.localizedDescription)"
        }
    }

    /// Verbindungstest KI (Issue #2): GET /v1/models mit dem Key aus der Keychain.
    private func testAIConnection(provider: AIProvider) async {
        testingProviders.insert(provider)
        defer { testingProviders.remove(provider) }
        guard let key = try? KeychainManager.load(service: keychainService, account: accountName(for: provider)),
              !key.isEmpty else {
            aiStatuses[provider] = .missingCredentials
            return
        }
        aiStatuses[provider] = await ConnectionTester.testAI(provider: provider, apiKey: key)
    }

    /// Verbindungstest iCloud (Issue #2): PROPFIND Depth:0 auf den principal
    /// von contacts.icloud.com mit Apple-ID + app-spezifischem Passwort.
    private func testICloudConnection() async {
        testingICloud = true
        defer { testingICloud = false }
        guard let id = try? KeychainManager.load(service: keychainService, account: "icloud.appleId"),
              let password = try? KeychainManager.load(service: keychainService, account: "icloud.appPassword"),
              !id.isEmpty, !password.isEmpty else {
            icloudStatus = .missingCredentials
            return
        }
        icloudStatus = await ConnectionTester.testICloud(appleId: id, appPassword: password)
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
            icloudStatus = .notTested
            statusMessage = "iCloud-Zugangsdaten wurden gelöscht."
        } catch {
            statusMessage = "Fehler beim Löschen: \(error.localizedDescription)"
        }
    }
}

#Preview {
    SettingsView(updater: SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil).updater)
}
