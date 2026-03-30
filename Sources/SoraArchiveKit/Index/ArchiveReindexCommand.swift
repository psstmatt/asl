import Foundation

public struct ArchiveIndexConfiguration: Codable, Sendable {
    public let schemaVersion: Int

    public init(schemaVersion: Int) {
        self.schemaVersion = schemaVersion
    }

    public static let current = ArchiveIndexConfiguration(schemaVersion: 1)
}

public protocol ArchiveRecordProvider: Sendable {
    func allRecordsForReindex() async throws -> [ArchiveEntityRecord]
}

public actor ArchiveReindexCommand {
    private let store: ArchiveIndexStore
    private let provider: ArchiveRecordProvider
    private let metadataURL: URL

    public init(store: ArchiveIndexStore, provider: ArchiveRecordProvider, metadataURL: URL) {
        self.store = store
        self.provider = provider
        self.metadataURL = metadataURL
    }

    public func runIfNeeded() async throws -> Bool {
        let current = ArchiveIndexConfiguration.current
        let saved = try loadSavedConfiguration()
        guard saved?.schemaVersion != current.schemaVersion else {
            return false
        }

        try store.clear()
        let records = try await provider.allRecordsForReindex()
        try store.upsert(records: records)
        try save(configuration: current)
        return true
    }

    private func loadSavedConfiguration() throws -> ArchiveIndexConfiguration? {
        guard FileManager.default.fileExists(atPath: metadataURL.path) else {
            return nil
        }
        let data = try Data(contentsOf: metadataURL)
        return try JSONDecoder().decode(ArchiveIndexConfiguration.self, from: data)
    }

    private func save(configuration: ArchiveIndexConfiguration) throws {
        let data = try JSONEncoder().encode(configuration)
        try FileManager.default.createDirectory(
            at: metadataURL.deletingLastPathComponent(),
            withIntermediateDirectories: true,
            attributes: nil
        )
        try data.write(to: metadataURL, options: .atomic)
    }
}
