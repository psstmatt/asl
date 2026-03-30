import Foundation

public struct Video: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String?
    public let prompt: String
    public let asset: AssetMetadata
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: String,
        title: String? = nil,
        prompt: String,
        asset: AssetMetadata,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.title = title
        self.prompt = prompt
        self.asset = asset
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
