import SwiftUI

struct LibraryView: View {
    let items: [LibraryItem]
    let onOpenLibrary: () -> Void
    let onRevealInFinder: (LibraryItem) -> Void
    let onOpenVideo: (LibraryItem) -> Void
    let onOpenMetadataJSON: (LibraryItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            List(items) { item in
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.title)
                        .font(.headline)
                    Text(item.filePath)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack {
                        Button("Reveal in Finder") { onRevealInFinder(item) }
                        Button("Open video") { onOpenVideo(item) }
                        Button("Open metadata JSON") { onOpenMetadataJSON(item) }
                    }
                    .font(.caption)
                    .buttonStyle(.borderless)
                }
                .padding(.vertical, 4)
            }

            Button("Open", action: onOpenLibrary)
                .buttonStyle(.borderedProminent)
                .padding()
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .navigationTitle("Library")
    }
}

#Preview {
    NavigationStack {
        LibraryView(
            items: [
                LibraryItem(
                    title: "Session 01",
                    filePath: "/Users/demo/Library/Session01",
                    videoURL: URL(fileURLWithPath: "/tmp/video.mp4"),
                    metadataURL: URL(fileURLWithPath: "/tmp/meta.json")
                )
            ],
            onOpenLibrary: {},
            onRevealInFinder: { _ in },
            onOpenVideo: { _ in },
            onOpenMetadataJSON: { _ in }
        )
    }
}
