import Foundation

public enum ArchiveEntityStatus: String, Codable, Sendable {
    case draft
    case queued
    case processing
    case ready
    case failed
    case unknown
}

public struct ArchiveEntityRecord: Identifiable, Codable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case video
        case draft
        case like
        case character
    }

    public let id: String
    public let kind: Kind
    public let title: String
    public let prompt: String
    public let createdAt: Date
    public let updatedAt: Date
    public let status: ArchiveEntityStatus
    public let characterRefs: [String]
    public let tags: [String]

    public init(
        id: String,
        kind: Kind,
        title: String,
        prompt: String,
        createdAt: Date,
        updatedAt: Date,
        status: ArchiveEntityStatus,
        characterRefs: [String],
        tags: [String]
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.prompt = prompt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.status = status
        self.characterRefs = characterRefs
        self.tags = tags
    }
}

public struct ArchiveIndexFilters: Hashable, Sendable {
    public var kinds: Set<ArchiveEntityRecord.Kind>
    public var statuses: Set<ArchiveEntityStatus>
    public var characterRefs: Set<String>
    public var tags: Set<String>
    public var createdFrom: Date?
    public var createdTo: Date?

    public init(
        kinds: Set<ArchiveEntityRecord.Kind> = [],
        statuses: Set<ArchiveEntityStatus> = [],
        characterRefs: Set<String> = [],
        tags: Set<String> = [],
        createdFrom: Date? = nil,
        createdTo: Date? = nil
    ) {
        self.kinds = kinds
        self.statuses = statuses
        self.characterRefs = characterRefs
        self.tags = tags
        self.createdFrom = createdFrom
        self.createdTo = createdTo
    }

    public static let none = ArchiveIndexFilters()
}

public struct ArchiveSearchRequest: Hashable, Sendable {
    public var query: String
    public var filters: ArchiveIndexFilters
    public var limit: Int
    public var offset: Int

    public init(
        query: String = "",
        filters: ArchiveIndexFilters = .none,
        limit: Int = 100,
        offset: Int = 0
    ) {
        self.query = query
        self.filters = filters
        self.limit = limit
        self.offset = offset
    }
}
