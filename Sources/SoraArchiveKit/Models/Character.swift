import Foundation

public struct Character: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let description: String?
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: String,
        name: String,
        description: String? = nil,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
