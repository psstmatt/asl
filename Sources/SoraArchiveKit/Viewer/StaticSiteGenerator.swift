import Foundation

public struct ArchiveItem: Codable, Identifiable {
    public enum Status: String, Codable, CaseIterable {
        case published
        case draft
        case archived
    }

    public let id: String
    public let title: String
    public let createdAt: Date
    public let status: Status
    public let tags: [String]
    public let characters: [String]
    public let mediaRelativePath: String?
    public let summary: String?

    public init(
        id: String,
        title: String,
        createdAt: Date,
        status: Status,
        tags: [String] = [],
        characters: [String] = [],
        mediaRelativePath: String? = nil,
        summary: String? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.status = status
        self.tags = tags
        self.characters = characters
        self.mediaRelativePath = mediaRelativePath
        self.summary = summary
    }
}

public struct ArchiveExport: Codable {
    public let generatedAt: Date
    public let videos: [ArchiveItem]
    public let drafts: [ArchiveItem]
    public let likes: [ArchiveItem]
    public let characters: [ArchiveItem]

    public init(
        generatedAt: Date = Date(),
        videos: [ArchiveItem],
        drafts: [ArchiveItem],
        likes: [ArchiveItem],
        characters: [ArchiveItem]
    ) {
        self.generatedAt = generatedAt
        self.videos = videos
        self.drafts = drafts
        self.likes = likes
        self.characters = characters
    }
}

public final class StaticSiteGenerator {
    private let fileManager: FileManager
    private let isoFormatter: ISO8601DateFormatter

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
        self.isoFormatter = ISO8601DateFormatter()
        self.isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    }

    /// Builds a static viewer in `archiveRoot/viewer` with list and detail pages.
    public func generateViewer(archive: ArchiveExport, archiveRoot: URL) throws {
        let viewerRoot = archiveRoot.appendingPathComponent("viewer", isDirectory: true)
        let dataRoot = viewerRoot.appendingPathComponent("data", isDirectory: true)
        let detailsRoot = viewerRoot.appendingPathComponent("items", isDirectory: true)

        try createDirectory(viewerRoot)
        try createDirectory(dataRoot)
        try createDirectory(detailsRoot)

        try writeDataFiles(archive, to: dataRoot)
        try writeListPages(to: viewerRoot)
        try writeDetailPages(for: archive, to: detailsRoot)
        try writeIndexPage(archive: archive, viewerRoot: viewerRoot)
    }

    private func writeDataFiles(_ archive: ArchiveExport, to dataRoot: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .custom { [weak self] date, encoder in
            var container = encoder.singleValueContainer()
            if let self {
                try container.encode(self.isoFormatter.string(from: date))
            } else {
                try container.encode(date.timeIntervalSince1970)
            }
        }

        try writeJSONFile(archive.videos, to: dataRoot.appendingPathComponent("videos.json"), using: encoder)
        try writeJSONFile(archive.drafts, to: dataRoot.appendingPathComponent("drafts.json"), using: encoder)
        try writeJSONFile(archive.likes, to: dataRoot.appendingPathComponent("likes.json"), using: encoder)
        try writeJSONFile(archive.characters, to: dataRoot.appendingPathComponent("characters.json"), using: encoder)

        let manifest = [
            "generatedAt": isoFormatter.string(from: archive.generatedAt),
            "datasets": ["videos", "drafts", "likes", "characters"]
        ] as [String: Any]

        let manifestData = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        try manifestData.write(to: dataRoot.appendingPathComponent("manifest.json"), options: .atomic)
    }

    private func writeListPages(to viewerRoot: URL) throws {
        try writeString(listPageHTML(dataset: "videos", title: "Videos"), to: viewerRoot.appendingPathComponent("videos.html"))
        try writeString(listPageHTML(dataset: "drafts", title: "Drafts"), to: viewerRoot.appendingPathComponent("drafts.html"))
        try writeString(listPageHTML(dataset: "likes", title: "Likes"), to: viewerRoot.appendingPathComponent("likes.html"))
        try writeString(listPageHTML(dataset: "characters", title: "Characters"), to: viewerRoot.appendingPathComponent("characters.html"))
    }

    private func writeDetailPages(for archive: ArchiveExport, to detailsRoot: URL) throws {
        for item in allItems(from: archive) {
            let page = detailPageHTML(for: item)
            try writeString(page, to: detailsRoot.appendingPathComponent("\(escapedPath(item.id)).html"))
        }
    }

    private func writeIndexPage(archive: ArchiveExport, viewerRoot: URL) throws {
        let html = """
        <!doctype html>
        <html lang=\"en\">
          <head>
            <meta charset=\"utf-8\" />
            <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\" />
            <title>Sora Archive Viewer</title>
            <style>
              body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 24px; color: #1f2937; }
              .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(180px, 1fr)); gap: 12px; margin-top: 20px; }
              .card { border: 1px solid #d1d5db; border-radius: 12px; padding: 16px; text-decoration: none; color: inherit; }
              .muted { color: #6b7280; }
            </style>
          </head>
          <body>
            <h1>Sora Archive Viewer</h1>
            <p class=\"muted\">Generated: \(isoFormatter.string(from: archive.generatedAt))</p>
            <div class=\"grid\">
              <a class=\"card\" href=\"videos.html\">🎬 Videos</a>
              <a class=\"card\" href=\"drafts.html\">📝 Drafts</a>
              <a class=\"card\" href=\"likes.html\">❤️ Likes</a>
              <a class=\"card\" href=\"characters.html\">👤 Characters</a>
            </div>
          </body>
        </html>
        """
        try writeString(html, to: viewerRoot.appendingPathComponent("index.html"))
    }

    private func listPageHTML(dataset: String, title: String) -> String {
        """
        <!doctype html>
        <html lang=\"en\">
          <head>
            <meta charset=\"utf-8\" />
            <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\" />
            <title>\(title) - Sora Archive Viewer</title>
            <style>
              body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 24px; color: #111827; }
              .toolbar { display: flex; gap: 8px; flex-wrap: wrap; margin: 14px 0; }
              select, input { padding: 8px; border-radius: 8px; border: 1px solid #d1d5db; }
              .item { border: 1px solid #e5e7eb; border-radius: 10px; padding: 12px; margin-bottom: 8px; }
              .muted { color: #6b7280; font-size: 13px; }
              a { color: #2563eb; text-decoration: none; }
            </style>
          </head>
          <body>
            <a href=\"index.html\">← Home</a>
            <h1>\(title)</h1>
            <div class=\"toolbar\">
              <select id=\"sort\">
                <option value=\"date_desc\">Newest first</option>
                <option value=\"date_asc\">Oldest first</option>
              </select>
              <select id=\"status\"><option value=\"\">All status</option></select>
              <input id=\"tag\" placeholder=\"Filter by tag\" />
              <input id=\"character\" placeholder=\"Filter by character\" />
            </div>
            <div id=\"results\"></div>
            <script>
              const dataset = \"\(dataset)\";
              const iso = (d) => new Date(d);
              const byDate = (a,b,asc=false) => asc ? iso(a.createdAt)-iso(b.createdAt) : iso(b.createdAt)-iso(a.createdAt);

              async function load() {
                const rows = await fetch(`data/${dataset}.json`).then(r => r.json());
                const statuses = [...new Set(rows.map(r => r.status))].sort();
                const statusSelect = document.getElementById('status');
                statuses.forEach(s => {
                  const opt = document.createElement('option');
                  opt.value = s;
                  opt.textContent = s;
                  statusSelect.appendChild(opt);
                });

                const controls = ['sort', 'status', 'tag', 'character'];
                controls.forEach(id => document.getElementById(id).addEventListener('input', () => render(rows)));
                render(rows);
              }

              function render(rows) {
                const sort = document.getElementById('sort').value;
                const status = document.getElementById('status').value.toLowerCase();
                const tag = document.getElementById('tag').value.trim().toLowerCase();
                const character = document.getElementById('character').value.trim().toLowerCase();

                let filtered = rows.filter(r => {
                  if (status && String(r.status).toLowerCase() !== status) return false;
                  if (tag && !(r.tags || []).some(t => String(t).toLowerCase().includes(tag))) return false;
                  if (character && !(r.characters || []).some(c => String(c).toLowerCase().includes(character))) return false;
                  return true;
                });

                filtered.sort((a,b) => byDate(a,b,sort === 'date_asc'));
                const results = document.getElementById('results');
                results.innerHTML = filtered.map(item => `
                  <article class=\"item\">
                    <h3><a href=\"items/${encodeURIComponent(item.id)}.html\">${escapeHtml(item.title)}</a></h3>
                    <div class=\"muted\">${item.createdAt} • ${item.status}</div>
                    <div class=\"muted\">tags: ${(item.tags||[]).join(', ') || '—'} | characters: ${(item.characters||[]).join(', ') || '—'}</div>
                  </article>
                `).join('') || '<p>No items match.</p>';
              }

              function escapeHtml(v) {
                return String(v)
                  .replace(/&/g, '&amp;')
                  .replace(/</g, '&lt;')
                  .replace(/>/g, '&gt;')
                  .replace(/\"/g, '&quot;')
                  .replace(/'/g, '&#039;');
              }

              load();
            </script>
          </body>
        </html>
        """
    }

    private func detailPageHTML(for item: ArchiveItem) -> String {
        let title = htmlEscape(item.title)
        let summary = htmlEscape(item.summary ?? "")
        let tags = item.tags.map(htmlEscape).joined(separator: ", ")
        let characters = item.characters.map(htmlEscape).joined(separator: ", ")
        let mediaBlock: String

        if let mediaPath = item.mediaRelativePath {
            let safePath = htmlEscape(mediaPath)
            mediaBlock = "<p><a href=\"../\(safePath)\">Open media file</a></p>"
        } else {
            mediaBlock = "<p>No local media path provided.</p>"
        }

        return """
        <!doctype html>
        <html lang=\"en\">
          <head>
            <meta charset=\"utf-8\" />
            <meta name=\"viewport\" content=\"width=device-width, initial-scale=1\" />
            <title>\(title)</title>
            <style> body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; margin: 24px; } </style>
          </head>
          <body>
            <a href=\"../index.html\">← Home</a>
            <h1>\(title)</h1>
            <p><strong>Date:</strong> \(isoFormatter.string(from: item.createdAt))</p>
            <p><strong>Status:</strong> \(item.status.rawValue)</p>
            <p><strong>Tags:</strong> \(tags.isEmpty ? "—" : tags)</p>
            <p><strong>Characters:</strong> \(characters.isEmpty ? "—" : characters)</p>
            <p>\(summary.isEmpty ? "No summary." : summary)</p>
            \(mediaBlock)
          </body>
        </html>
        """
    }

    private func allItems(from archive: ArchiveExport) -> [ArchiveItem] {
        archive.videos + archive.drafts + archive.likes + archive.characters
    }

    private func createDirectory(_ url: URL) throws {
        try fileManager.createDirectory(at: url, withIntermediateDirectories: true)
    }

    private func writeJSONFile<T: Encodable>(_ value: T, to url: URL, using encoder: JSONEncoder) throws {
        let data = try encoder.encode(value)
        try data.write(to: url, options: .atomic)
    }

    private func writeString(_ value: String, to url: URL) throws {
        try value.data(using: .utf8)?.write(to: url, options: .atomic)
    }

    private func escapedPath(_ path: String) -> String {
        path.replacingOccurrences(of: "/", with: "_")
    }

    private func htmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#039;")
    }
}
