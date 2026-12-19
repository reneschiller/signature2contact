import SwiftUI
import Sparkle

@main
struct Signature2ContactApp: App {
    // Issue #6 (Sparkle-Updates): Standard-Updater-Controller startet den
    // Updater (automatische Prüfung laut SUEnableAutomaticChecks). Beim
    // Test-Host (xcodebuild test) wird kein Updater gestartet.
    private let updaterController = SPUStandardUpdaterController(
        startingUpdater: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        Settings {
            SettingsView(updater: updaterController.updater)
        }
    }
}
