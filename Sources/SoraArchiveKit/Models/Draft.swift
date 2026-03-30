import Foundation

public struct Draft: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let prompt: String
    public let status: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: String,
        prompt: String,
        status: String,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.prompt = prompt
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
