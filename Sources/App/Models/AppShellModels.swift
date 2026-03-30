import Foundation

struct LibraryItem: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let filePath: String
    let videoURL: URL
    let metadataURL: URL
}

enum ResumeTransferStatus: String {
    case idle = "Not started"
    case downloading = "Downloading"
    case paused = "Paused"
    case resumable = "Resumable"
    case completed = "Completed"
    case failed = "Failed"

    var description: String { rawValue }
}
