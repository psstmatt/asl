import SwiftUI

struct ConnectOrImportView: View {
    let isConnected: Bool
    let lastArchivePath: String
    let onImport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(isConnected ? "Source Connected" : "No Source Connected", systemImage: isConnected ? "checkmark.circle.fill" : "bolt.horizontal.circle")
                .foregroundStyle(isConnected ? .green : .orange)

            Text("Import a local archive or connect a source to begin syncing your library.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if !lastArchivePath.isEmpty {
                LabeledContent("Last archive", value: lastArchivePath)
                    .font(.caption)
            }

            Spacer()

            Button("Import", action: onImport)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding()
        .navigationTitle("Connect or Import")
    }
}

#Preview {
    NavigationStack {
        ConnectOrImportView(
            isConnected: false,
            lastArchivePath: "/Users/demo/Downloads/archive.zip",
            onImport: {}
        )
    }
}
