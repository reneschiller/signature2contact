import Foundation

enum AIProvider: String, CaseIterable, Identifiable {
    case mistral = "Mistral"
    case openAI = "OpenAI"

    var id: String { rawValue }
}

enum AppSettings {
    private static let providerKey = "selectedProvider"

    static var selectedProvider: AIProvider {
        get {
            AIProvider(rawValue: UserDefaults.standard.string(forKey: providerKey) ?? "") ?? .mistral
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: providerKey)
        }
    }
}
