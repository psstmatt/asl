import Foundation

public struct AssetMetadata: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let filename: String
    public let relativePath: String
    public let mimeType: String?
    public let byteSize: Int64?
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: String,
        filename: String,
        relativePath: String,
        mimeType: String? = nil,
        byteSize: Int64? = nil,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.filename = filename
        self.relativePath = relativePath
        self.mimeType = mimeType
        self.byteSize = byteSize
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
