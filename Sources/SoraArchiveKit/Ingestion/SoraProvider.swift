import Foundation

public protocol SoraProvider: Sendable {
    func fetchVideos() async throws -> [Video]
    func fetchDrafts() async throws -> [Draft]
    func fetchLikes() async throws -> [Like]
    func fetchCharacters() async throws -> [Character]
    func downloadAsset(id: String) async throws -> URL
}
