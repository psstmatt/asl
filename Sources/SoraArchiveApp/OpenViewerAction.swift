import AppKit
import Foundation

public enum OpenViewerAction {
    /// Opens `viewer/index.html` in the default browser.
    @discardableResult
    public static func openViewer(at archiveRoot: URL) -> Bool {
        let indexURL = archiveRoot
            .appendingPathComponent("viewer", isDirectory: true)
            .appendingPathComponent("index.html", isDirectory: false)

        guard FileManager.default.fileExists(atPath: indexURL.path) else {
            return false
        }

        return NSWorkspace.shared.open(indexURL)
    }
}
