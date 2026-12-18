import Foundation

enum AIProvider: String, CaseIterable, Identifiable {
    case mistral = "Mistral"
    case openAI = "OpenAI"

    var id: String { rawValue }
}
