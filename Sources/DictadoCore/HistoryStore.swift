import Foundation
import SQLite3

/// One dictation saved in the local history.
public struct Dictation: Identifiable, Equatable, Sendable {
    public var id: Int64
    public var createdAt: Date
    public var text: String
    public var audioSeconds: Double
    /// Time from the end of the recording until the text was ready, in milliseconds.
    public var latencyMs: Int
    public var appName: String?
    public var appBundleID: String?
    public var language: String?
    /// The transcription before the AI editor cleaned it (ADR 0013), when the
    /// editor changed something. nil if the text was pasted as transcribed.
    public var originalText: String?

    public init(id: Int64 = 0, createdAt: Date = Date(), text: String, audioSeconds: Double,
                latencyMs: Int, appName: String? = nil, appBundleID: String? = nil,
                language: String? = nil, originalText: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.text = text
        self.audioSeconds = audioSeconds
        self.latencyMs = latencyMs
        self.appName = appName
        self.appBundleID = appBundleID
        self.language = language
        self.originalText = originalText
    }
}

public enum HistoryError: Error, Equatable {
    case sqlite(code: Int32, message: String)
}

/// Local dictation history stored in SQLite (system library, no extra dependencies).
///
/// Every query uses prepared statements with bound parameters, never string
/// interpolation, so dictated text can never be interpreted as SQL.
public final class HistoryStore: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSLock()

    /// Opens (or creates) the database. Pass `nil` for an in-memory store (tests).
    public init(url: URL?) throws {
        let path = url?.path ?? ":memory:"
        if let url {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        guard sqlite3_open_v2(path, &db, flags, nil) == SQLITE_OK else {
            let error = Self.error(db)
            sqlite3_close(db)
            throw error
        }
        if let url {
            // History may contain personal text: readable by the current user only.
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
        try execute("""
            CREATE TABLE IF NOT EXISTS dictations (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                created_at REAL NOT NULL,
                text TEXT NOT NULL,
                audio_seconds REAL NOT NULL,
                latency_ms INTEGER NOT NULL,
                app_name TEXT,
                app_bundle_id TEXT,
                language TEXT
            );
            CREATE INDEX IF NOT EXISTS idx_dictations_created_at ON dictations(created_at);
            """)
        // v0.2: the original transcription next to the edited text. Older
        // databases get the column added (SQLite has no ADD COLUMN IF NOT EXISTS).
        if try !columns().contains("original_text") {
            try execute("ALTER TABLE dictations ADD COLUMN original_text TEXT")
        }
    }

    private func columns() throws -> [String] {
        try locked {
            let stmt = try prepare("PRAGMA table_info(dictations)")
            defer { sqlite3_finalize(stmt) }
            var names: [String] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let name = Self.string(stmt, 1) { names.append(name) }
            }
            return names
        }
    }

    deinit {
        sqlite3_close(db)
    }

    @discardableResult
    public func insert(_ dictation: Dictation) throws -> Dictation {
        try locked {
            let stmt = try prepare("""
                INSERT INTO dictations
                    (created_at, text, audio_seconds, latency_ms, app_name, app_bundle_id, language, original_text)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """)
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_double(stmt, 1, dictation.createdAt.timeIntervalSince1970)
            bind(stmt, 2, dictation.text)
            sqlite3_bind_double(stmt, 3, dictation.audioSeconds)
            sqlite3_bind_int64(stmt, 4, Int64(dictation.latencyMs))
            bind(stmt, 5, dictation.appName)
            bind(stmt, 6, dictation.appBundleID)
            bind(stmt, 7, dictation.language)
            bind(stmt, 8, dictation.originalText)
            try step(stmt)
            var saved = dictation
            saved.id = sqlite3_last_insert_rowid(db)
            return saved
        }
    }

    /// Most recent dictations first. `search` filters by text or app name (case-insensitive).
    public func recent(limit: Int = 200, search: String? = nil) throws -> [Dictation] {
        try locked {
            let query = search?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let sql = """
                SELECT id, created_at, text, audio_seconds, latency_ms, app_name, app_bundle_id, language, original_text
                FROM dictations
                \(query.isEmpty ? "" : "WHERE text LIKE ? ESCAPE '\\' OR app_name LIKE ? ESCAPE '\\'")
                ORDER BY created_at DESC, id DESC
                LIMIT ?
                """
            let stmt = try prepare(sql)
            defer { sqlite3_finalize(stmt) }
            var index: Int32 = 1
            if !query.isEmpty {
                let pattern = "%" + Self.escapeLike(query) + "%"
                bind(stmt, 1, pattern)
                bind(stmt, 2, pattern)
                index = 3
            }
            sqlite3_bind_int64(stmt, index, Int64(limit))

            var rows: [Dictation] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                rows.append(Dictation(
                    id: sqlite3_column_int64(stmt, 0),
                    createdAt: Date(timeIntervalSince1970: sqlite3_column_double(stmt, 1)),
                    text: Self.string(stmt, 2) ?? "",
                    audioSeconds: sqlite3_column_double(stmt, 3),
                    latencyMs: Int(sqlite3_column_int64(stmt, 4)),
                    appName: Self.string(stmt, 5),
                    appBundleID: Self.string(stmt, 6),
                    language: Self.string(stmt, 7),
                    originalText: Self.string(stmt, 8)))
            }
            return rows
        }
    }

    public func count() throws -> Int {
        try locked {
            let stmt = try prepare("SELECT COUNT(*) FROM dictations")
            defer { sqlite3_finalize(stmt) }
            guard sqlite3_step(stmt) == SQLITE_ROW else { return 0 }
            return Int(sqlite3_column_int64(stmt, 0))
        }
    }

    public func delete(id: Int64) throws {
        try locked {
            let stmt = try prepare("DELETE FROM dictations WHERE id = ?")
            defer { sqlite3_finalize(stmt) }
            sqlite3_bind_int64(stmt, 1, id)
            try step(stmt)
        }
    }

    public func deleteAll() throws {
        try locked {
            try execute("DELETE FROM dictations; VACUUM;")
        }
    }

    // MARK: - Helpers

    /// Escapes `%`, `_` and `\` so user text is matched literally inside LIKE.
    static func escapeLike(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "%", with: "\\%")
            .replacingOccurrences(of: "_", with: "\\_")
    }

    private func locked<T>(_ body: () throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw Self.error(db) }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer? {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { throw Self.error(db) }
        return stmt
    }

    private func step(_ stmt: OpaquePointer?) throws {
        guard sqlite3_step(stmt) == SQLITE_DONE else { throw Self.error(db) }
    }

    /// SQLITE_TRANSIENT makes SQLite copy the string before Swift frees it.
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    private func bind(_ stmt: OpaquePointer?, _ index: Int32, _ value: String?) {
        if let value {
            sqlite3_bind_text(stmt, index, value, -1, Self.transient)
        } else {
            sqlite3_bind_null(stmt, index)
        }
    }

    private static func string(_ stmt: OpaquePointer?, _ column: Int32) -> String? {
        guard let cString = sqlite3_column_text(stmt, column) else { return nil }
        return String(cString: cString)
    }

    private static func error(_ db: OpaquePointer?) -> HistoryError {
        let message = db.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
        return .sqlite(code: db.map { sqlite3_errcode($0) } ?? -1, message: message)
    }
}
