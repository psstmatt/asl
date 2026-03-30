import Foundation
import XCTest
@testable import SoraArchiveKit

final class OfficialExportProviderTests: XCTestCase {
    func testParsesFixtureBundle() async throws {
        let provider = OfficialExportProvider(bundleURL: fixtureURL("SampleExport"))

        let videos = try await provider.fetchVideos()
        let drafts = try await provider.fetchDrafts()
        let likes = try await provider.fetchLikes()
        let characters = try await provider.fetchCharacters()
        let assetURL = try await provider.downloadAsset(id: "asset_vid_001")

        XCTAssertEqual(videos.count, 1)
        XCTAssertEqual(videos.first?.id, "video_001")
        XCTAssertEqual(drafts.first?.id, "draft_001")
        XCTAssertEqual(likes.first?.targetID, "video_001")
        XCTAssertEqual(characters.first?.name, "Traveler")
        XCTAssertTrue(FileManager.default.fileExists(atPath: assetURL.path))
    }

    func testFailsFastWhenSchemaVersionChanges() async throws {
        let sourceFixture = fixtureURL("SampleExport")
        let tempFixture = try makeTemporaryFixtureCopy(from: sourceFixture)

        let schemaURL = tempFixture.appendingPathComponent("schema.json")
        try "{\n  \"version\": 99\n}\n".write(to: schemaURL, atomically: true, encoding: .utf8)

        let provider = OfficialExportProvider(bundleURL: tempFixture)

        do {
            _ = try await provider.fetchVideos()
            XCTFail("Expected schema mismatch")
        } catch let error as OfficialExportProvider.Error {
            XCTAssertEqual(
                error,
                .schemaVersionMismatch(expected: 1, actual: 99)
            )
        }
    }

    private func fixtureURL(_ name: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures")
            .appendingPathComponent(name)
    }

    private func makeTemporaryFixtureCopy(from source: URL) throws -> URL {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)

        try FileManager.default.copyItem(at: source, to: tempURL)
        return tempURL
    }
}
