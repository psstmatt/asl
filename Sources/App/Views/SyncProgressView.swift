import SwiftUI

struct SyncProgressView: View {
    let progress: Double
    let status: ResumeTransferStatus
    let downloadedBytes: Int64
    let totalBytes: Int64
    let lastSyncTime: String
    let onDownload: () -> Void

    private var byteSummary: String {
        "\(ByteCountFormatter.string(fromByteCount: downloadedBytes, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Background Download")
                .font(.headline)

            ProgressView(value: progress)
            Text(byteSummary)
                .font(.caption)
                .foregroundStyle(.secondary)

            LabeledContent("Transfer status", value: status.description)
            LabeledContent("Last successful sync", value: lastSyncTime)
                .font(.caption)

            if status == .resumable || status == .paused {
                Label("Transfer can resume from the last saved checkpoint.", systemImage: "arrow.clockwise.circle")
                    .foregroundStyle(.orange)
                    .font(.caption)
            }

            Spacer()

            Button("Download", action: onDownload)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding()
        .navigationTitle("Sync Progress")
    }
}

#Preview {
    NavigationStack {
        SyncProgressView(
            progress: 0.54,
            status: .resumable,
            downloadedBytes: 1_400_000_000,
            totalBytes: 2_600_000_000,
            lastSyncTime: "2026-03-30 20:10 UTC",
            onDownload: {}
        )
    }
}
