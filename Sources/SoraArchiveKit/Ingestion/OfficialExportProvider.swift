import Foundation

public struct OfficialExportProvider: SoraProvider {
    public struct Schema: Codable, Sendable {
        public static let supportedVersion = 1

        public let version: Int
    }

    public enum Error: Swift.Error, LocalizedError, Equatable {
        case missingFile(String)
        case schemaVersionMismatch(expected: Int, actual: Int)
        case assetMissing(String)

        public var errorDescription: String? {
            switch self {
            case let .missingFile(filename):
                return "The export bundle is missing \(filename)."
            case let .schemaVersionMismatch(expected, actual):
                return "Unsupported export schema version \(actual). Expected version \(expected). Please regenerate your export bundle with a supported schema."
            case let .assetMissing(id):
                return "Could not locate media file for asset ID \(id)."
            }
        }
    }

    private let bundleURL: URL
    private let decoder: JSONDecoder

    public init(bundleURL: URL) {
        self.bundleURL = bundleURL

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    public func fetchVideos() async throws -> [Video] {
        try validateSchema()
        return try loadArray(fileName: "videos.json", as: Video.self)
    }

    public func fetchDrafts() async throws -> [Draft] {
        try validateSchema()
        return try loadArray(fileName: "drafts.json", as: Draft.self)
    }

    public func fetchLikes() async throws -> [Like] {
        try validateSchema()
        return try loadArray(fileName: "likes.json", as: Like.self)
    }

    public func fetchCharacters() async throws -> [Character] {
        try validateSchema()
        return try loadArray(fileName: "characters.json", as: Character.self)
    }

    public func downloadAsset(id: String) async throws -> URL {
        try validateSchema()

        let assets = try loadArray(fileName: "assets.json", as: AssetMetadata.self)
        guard let metadata = assets.first(where: { $0.id == id }) else {
            throw Error.assetMissing(id)
        }

        let resolved = bundleURL.appendingPathComponent(metadata.relativePath)
        guard FileManager.default.fileExists(atPath: resolved.path) else {
            throw Error.assetMissing(id)
        }

        return resolved
    }

    private func validateSchema() throws {
        let schema: Schema = try loadObject(fileName: "schema.json", as: Schema.self)
        guard schema.version == Schema.supportedVersion else {
            throw Error.schemaVersionMismatch(
                expected: Schema.supportedVersion,
                actual: schema.version
            )
        }
    }

    private func loadArray<T: Decodable>(fileName: String, as _: T.Type) throws -> [T] {
        try loadObject(fileName: fileName, as: [T].self)
    }

    private func loadObject<T: Decodable>(fileName: String, as _: T.Type) throws -> T {
        let fileURL = bundleURL.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw Error.missingFile(fileName)
        }

        let data = try Data(contentsOf: fileURL)
        return try decoder.decode(T.self, from: data)
    }
}
