import Foundation

/// Zentrale Stelle für deutsche Fehlermeldungen in der UI (Spec §11 Punkt 6):
/// AIError und CardDAVError liefern über LocalizedError bereits deutsche Texte;
/// hier einheitlich für Status/Alert aufbereitet.
enum ErrorMessages {

    /// Deutsche, präsentable Fehlermeldung für Statuszeile und Alert.
    static func describe(_ error: Error) -> String {
        if let localized = error as? LocalizedError,
           let message = localized.errorDescription,
           !message.isEmpty {
            return message
        }
        return error.localizedDescription
    }
}
