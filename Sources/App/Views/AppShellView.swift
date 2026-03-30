import SwiftUI

struct AppShellView: View {
    @AppStorage("lastArchivePath") private var lastArchivePath = ""
    @AppStorage("lastSyncTime") private var lastSyncTime = "Never"
    @AppStorage("errorBanner") private var errorBanner = ""

    @State private var isConnected = false
    @State private var progress = 0.0
    @State private var downloadedBytes: Int64 = 0
    @State private var totalBytes: Int64 = 2_600_000_000
    @State private var transferStatus: ResumeTransferStatus = .idle
    @State private var libraryItems: [LibraryItem] = [
        LibraryItem(
            title: "Imported Archive",
            filePath: "/Users/demo/Library/ImportedArchive",
            videoURL: URL(fileURLWithPath: "/Users/demo/Library/ImportedArchive/video.mp4"),
            metadataURL: URL(fileURLWithPath: "/Users/demo/Library/ImportedArchive/metadata.json")
        )
    ]

    var body: some View {
        TabView {
            NavigationStack {
                ConnectOrImportView(
                    isConnected: isConnected,
                    lastArchivePath: lastArchivePath,
                    onImport: importArchive
                )
            }
            .tabItem {
                Label("Connect", systemImage: "externaldrive")
            }

            NavigationStack {
                SyncProgressView(
                    progress: progress,
                    status: transferStatus,
                    downloadedBytes: downloadedBytes,
                    totalBytes: totalBytes,
                    lastSyncTime: lastSyncTime,
                    onDownload: startOrResumeDownload
                )
            }
            .tabItem {
                Label("Sync", systemImage: "arrow.triangle.2.circlepath")
            }

            NavigationStack {
                LibraryView(
                    items: libraryItems,
                    onOpenLibrary: openLibrary,
                    onRevealInFinder: revealInFinder,
                    onOpenVideo: openVideo,
                    onOpenMetadataJSON: openMetadata
                )
            }
            .tabItem {
                Label("Library", systemImage: "books.vertical")
            }
        }
        .safeAreaInset(edge: .top) {
            if !errorBanner.isEmpty {
                Text(errorBanner)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(.red)
            }
        }
    }

    private func importArchive() {
        lastArchivePath = "/Users/demo/Downloads/latest-archive.zip"
        isConnected = true
        errorBanner = ""
    }

    private func startOrResumeDownload() {
        transferStatus = .downloading
        progress = min(progress + 0.25, 1.0)
        downloadedBytes = Int64(Double(totalBytes) * progress)

        if progress >= 1 {
            transferStatus = .completed
            lastSyncTime = Self.syncFormatter.string(from: Date())
        } else {
            transferStatus = .resumable
        }
    }

    private func openLibrary() {
        errorBanner = ""
    }

    private func revealInFinder(_ item: LibraryItem) {
        print("Reveal in Finder: \(item.filePath)")
    }

    private func openVideo(_ item: LibraryItem) {
        print("Open video: \(item.videoURL.path())")
    }

    private func openMetadata(_ item: LibraryItem) {
        print("Open metadata JSON: \(item.metadataURL.path())")
    }

    private static let syncFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}

#Preview {
    AppShellView()
}
