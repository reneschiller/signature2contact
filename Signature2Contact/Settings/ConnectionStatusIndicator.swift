import SwiftUI

/// Kleiner Statusindikator für den Verbindungstest (Issue #2):
/// farbiger Punkt + Kurztext (grün = verbunden, rot = Fehler mit Ursache).
struct ConnectionStatusIndicator: View {
    let status: ConnectionStatus
    let service: ConnectionService

    private var dotColor: Color {
        switch status {
        case .connected:
            return .green
        case .notTested:
            return .secondary
        default:
            return .red
        }
    }

    private var textColor: Color {
        switch status {
        case .connected:
            return .primary
        case .notTested:
            return .secondary
        default:
            return .red
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 10, height: 10)
            Text(status.cause(for: service))
                .font(.footnote)
                .foregroundStyle(textColor)
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        ConnectionStatusIndicator(status: .connected, service: .ai)
        ConnectionStatusIndicator(status: .invalidCredentials, service: .ai)
        ConnectionStatusIndicator(status: .unreachable, service: .iCloud)
        ConnectionStatusIndicator(status: .quotaExhausted, service: .ai)
        ConnectionStatusIndicator(status: .notTested, service: .ai)
    }
    .padding()
}
