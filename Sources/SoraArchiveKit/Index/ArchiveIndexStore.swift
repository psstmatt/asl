import Foundation
import SQLite3

private let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public final class ArchiveIndexStore: @unchecked Sendable {
    public enum StoreError: Error {
        case openDatabase(String)
        case execute(String)
        case prepare(String)
        case bind(String)
        case step(String)
    }

    private let db: OpaquePointer

    public init(path: String) throws {
        var handle: OpaquePointer?
        if sqlite3_open_v2(path, &handle, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX, nil) != SQLITE_OK {
            let message = String(cString: sqlite3_errmsg(handle))
            sqlite3_close(handle)
            throw StoreError.openDatabase(message)
        }
        guard let handle else {
            throw StoreError.openDatabase("SQLite returned nil handle")
        }

        db = handle
        try configure()
    }

    deinit {
        sqlite3_close(db)
    }

    public func upsert(records: [ArchiveEntityRecord]) throws {
        guard !records.isEmpty else { return }

        try execute("BEGIN IMMEDIATE TRANSACTION")
        defer {
            _ = sqlite3_exec(db, "COMMIT", nil, nil, nil)
        }

        let sql = """
        INSERT INTO archive_items (
            id, kind, title, prompt, created_at, updated_at, status, character_refs, tags
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(id) DO UPDATE SET
            kind = excluded.kind,
            title = excluded.title,
            prompt = excluded.prompt,
            created_at = excluded.created_at,
            updated_at = excluded.updated_at,
            status = excluded.status,
            character_refs = excluded.character_refs,
            tags = excluded.tags;
        """

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.prepare(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }

        for record in records {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)

            try bind(record.id, at: 1, in: statement)
            try bind(record.kind.rawValue, at: 2, in: statement)
            try bind(record.title, at: 3, in: statement)
            try bind(record.prompt, at: 4, in: statement)
            sqlite3_bind_double(statement, 5, record.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(statement, 6, record.updatedAt.timeIntervalSince1970)
            try bind(record.status.rawValue, at: 7, in: statement)
            try bindJSON(record.characterRefs, at: 8, in: statement)
            try bindJSON(record.tags, at: 9, in: statement)

            guard sqlite3_step(statement) == SQLITE_DONE else {
                throw StoreError.step(String(cString: sqlite3_errmsg(db)))
            }
        }
    }

    public func search(_ request: ArchiveSearchRequest) throws -> [ArchiveEntityRecord] {
        var sql = """
        SELECT
            i.id,
            i.kind,
            i.title,
            i.prompt,
            i.created_at,
            i.updated_at,
            i.status,
            i.character_refs,
            i.tags
        FROM archive_items i
        """

        let hasQuery = !request.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hasQuery {
            sql += "\nJOIN archive_items_fts fts ON i.id = fts.id"
        }

        var conditions: [String] = []
        if hasQuery {
            conditions.append("archive_items_fts MATCH ?")
        }
        if !request.filters.kinds.isEmpty {
            let placeholders = Array(repeating: "?", count: request.filters.kinds.count).joined(separator: ",")
            conditions.append("i.kind IN (\(placeholders))")
        }
        if !request.filters.statuses.isEmpty {
            let placeholders = Array(repeating: "?", count: request.filters.statuses.count).joined(separator: ",")
            conditions.append("i.status IN (\(placeholders))")
        }
        if request.filters.createdFrom != nil {
            conditions.append("i.created_at >= ?")
        }
        if request.filters.createdTo != nil {
            conditions.append("i.created_at <= ?")
        }
        for _ in request.filters.characterRefs {
            conditions.append("EXISTS (SELECT 1 FROM json_each(i.character_refs) WHERE value = ?)")
        }
        for _ in request.filters.tags {
            conditions.append("EXISTS (SELECT 1 FROM json_each(i.tags) WHERE value = ?)")
        }

        if !conditions.isEmpty {
            sql += "\nWHERE " + conditions.joined(separator: " AND ")
        }

        sql += "\nORDER BY i.updated_at DESC LIMIT ? OFFSET ?;"

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else {
            throw StoreError.prepare(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(statement) }

        var bindIndex: Int32 = 1
        if hasQuery {
            try bind(ftsQuery(from: request.query), at: bindIndex, in: statement)
            bindIndex += 1
        }
        for kind in request.filters.kinds {
            try bind(kind.rawValue, at: bindIndex, in: statement)
            bindIndex += 1
        }
        for status in request.filters.statuses {
            try bind(status.rawValue, at: bindIndex, in: statement)
            bindIndex += 1
        }
        if let createdFrom = request.filters.createdFrom {
            sqlite3_bind_double(statement, bindIndex, createdFrom.timeIntervalSince1970)
            bindIndex += 1
        }
        if let createdTo = request.filters.createdTo {
            sqlite3_bind_double(statement, bindIndex, createdTo.timeIntervalSince1970)
            bindIndex += 1
        }
        for character in request.filters.characterRefs {
            try bind(character, at: bindIndex, in: statement)
            bindIndex += 1
        }
        for tag in request.filters.tags {
            try bind(tag, at: bindIndex, in: statement)
            bindIndex += 1
        }

        sqlite3_bind_int(statement, bindIndex, Int32(request.limit))
        sqlite3_bind_int(statement, bindIndex + 1, Int32(request.offset))

        var rows: [ArchiveEntityRecord] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            rows.append(try decodeRow(statement))
        }
        return rows
    }

    public func clear() throws {
        try execute("DELETE FROM archive_items;")
        try execute("DELETE FROM archive_items_fts;")
    }

    private func configure() throws {
        try execute("PRAGMA journal_mode=WAL;")
        try execute("PRAGMA foreign_keys=ON;")
        try execute("""
        CREATE TABLE IF NOT EXISTS archive_items (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            title TEXT NOT NULL,
            prompt TEXT NOT NULL,
            created_at REAL NOT NULL,
            updated_at REAL NOT NULL,
            status TEXT NOT NULL,
            character_refs TEXT NOT NULL,
            tags TEXT NOT NULL
        );
        """)
        try execute("""
        CREATE VIRTUAL TABLE IF NOT EXISTS archive_items_fts USING fts5(
            id UNINDEXED,
            title,
            prompt,
            content=''
        );
        """)
        try execute("""
        CREATE TRIGGER IF NOT EXISTS archive_items_ai AFTER INSERT ON archive_items BEGIN
            INSERT INTO archive_items_fts (rowid, id, title, prompt)
            VALUES (new.rowid, new.id, new.title, new.prompt);
        END;
        """)
        try execute("""
        CREATE TRIGGER IF NOT EXISTS archive_items_ad AFTER DELETE ON archive_items BEGIN
            DELETE FROM archive_items_fts WHERE rowid = old.rowid;
        END;
        """)
        try execute("""
        CREATE TRIGGER IF NOT EXISTS archive_items_au AFTER UPDATE ON archive_items BEGIN
            DELETE FROM archive_items_fts WHERE rowid = old.rowid;
            INSERT INTO archive_items_fts (rowid, id, title, prompt)
            VALUES (new.rowid, new.id, new.title, new.prompt);
        END;
        """)
    }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw StoreError.execute(String(cString: sqlite3_errmsg(db)))
        }
    }

    private func bind(_ value: String, at index: Int32, in statement: OpaquePointer?) throws {
        guard sqlite3_bind_text(statement, index, value, -1, SQLITE_TRANSIENT) == SQLITE_OK else {
            throw StoreError.bind(String(cString: sqlite3_errmsg(db)))
        }
    }

    private func bindJSON<T: Encodable>(_ value: T, at index: Int32, in statement: OpaquePointer?) throws {
        let data = try JSONEncoder().encode(value)
        guard let string = String(data: data, encoding: .utf8) else {
            throw StoreError.bind("Failed to encode JSON payload")
        }
        try bind(string, at: index, in: statement)
    }

    private func decodeRow(_ statement: OpaquePointer?) throws -> ArchiveEntityRecord {
        let id = stringColumn(statement, at: 0)
        let kind = ArchiveEntityRecord.Kind(rawValue: stringColumn(statement, at: 1)) ?? .video
        let title = stringColumn(statement, at: 2)
        let prompt = stringColumn(statement, at: 3)
        let createdAt = Date(timeIntervalSince1970: sqlite3_column_double(statement, 4))
        let updatedAt = Date(timeIntervalSince1970: sqlite3_column_double(statement, 5))
        let status = ArchiveEntityStatus(rawValue: stringColumn(statement, at: 6)) ?? .unknown
        let characterRefs: [String] = try decodeJSONColumn(statement, at: 7)
        let tags: [String] = try decodeJSONColumn(statement, at: 8)

        return ArchiveEntityRecord(
            id: id,
            kind: kind,
            title: title,
            prompt: prompt,
            createdAt: createdAt,
            updatedAt: updatedAt,
            status: status,
            characterRefs: characterRefs,
            tags: tags
        )
    }

    private func decodeJSONColumn<T: Decodable>(_ statement: OpaquePointer?, at index: Int32) throws -> T {
        let value = stringColumn(statement, at: index)
        guard let data = value.data(using: .utf8) else {
            throw StoreError.step("Invalid UTF-8 JSON payload")
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func stringColumn(_ statement: OpaquePointer?, at index: Int32) -> String {
        guard let cString = sqlite3_column_text(statement, index) else {
            return ""
        }
        return String(cString: cString)
    }

    private func ftsQuery(from userQuery: String) -> String {
        userQuery
            .split(whereSeparator: { $0.isWhitespace })
            .map { "\($0)*" }
            .joined(separator: " AND ")
    }
}
