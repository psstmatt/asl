import Foundation

public struct Like: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let targetID: String
    public let targetType: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(
        id: String,
        targetID: String,
        targetType: String,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.targetID = targetID
        self.targetType = targetType
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
