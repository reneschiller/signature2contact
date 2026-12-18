import SwiftUI

/// Merge-Dialog bei Duplikat (Spec §9): zweispaltig "In iCloud" vs. "Neu",
/// pro Feld Approve/Deny (Toggle), Buttons "Übernehmen & speichern" / "Abbrechen".
struct MergeView: View {
    let existing: Contact
    let incoming: Contact
    @Binding var rows: [MergeRow]
    let onAccept: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Duplikat in iCloud gefunden")
                    .font(.title2)
                    .bold()
                Text("\"\(incoming.firstName) \(incoming.lastName)\" existiert bereits in iCloud. Entscheide pro Feld, ob der neue Wert übernommen wird.")
                    .foregroundStyle(.secondary)
            }

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("Feld").font(.headline)
                    Text("In iCloud").font(.headline)
                    Text("Neu").font(.headline)
                    Text("Übernehmen").font(.headline)
                }
                Divider()
                ForEach($rows) { $row in
                    GridRow {
                        Text(row.label)
                        Text(row.existingValue.isEmpty ? "—" : row.existingValue)
                            .foregroundStyle(row.existingValue.isEmpty ? .secondary : .primary)
                        Text(row.incomingValue.isEmpty ? "—" : row.incomingValue)
                            .foregroundStyle(row.incomingValue.isEmpty ? .secondary : .primary)
                        Toggle("Übernehmen", isOn: $row.approved)
                            .labelsHidden()
                            .toggleStyle(.switch)
                    }
                }
            }

            HStack {
                Button("Abbrechen") {
                    onCancel()
                }
                Spacer()
                Button("Übernehmen & speichern") {
                    onAccept()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .frame(minWidth: 760, minHeight: 480)
    }
}

#Preview {
    MergeView(
        existing: Contact(firstName: "Max", lastName: "Mustermann", company: "Muster GmbH"),
        incoming: Contact(firstName: "Max", lastName: "Mustermann", company: "Muster AG", jobTitle: "Entwickler"),
        rows: .constant(ContactMerger.makeRows(
            existing: Contact(firstName: "Max", lastName: "Mustermann", company: "Muster GmbH"),
            incoming: Contact(firstName: "Max", lastName: "Mustermann", company: "Muster AG", jobTitle: "Entwickler")
        )),
        onAccept: {},
        onCancel: {}
    )
}
