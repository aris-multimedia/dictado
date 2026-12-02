import Foundation
import SQLite3
import Testing
@testable import DictadoCore

@Suite("History store")
struct HistoryStoreTests {
    func sample(_ text: String, at seconds: TimeInterval, app: String = "Code") -> Dictation {
        Dictation(createdAt: Date(timeIntervalSince1970: seconds), text: text,
                  audioSeconds: 3.2, latencyMs: 640, appName: app,
                  appBundleID: "com.example.\(app)", language: "es")
    }

    @Test func keepsTheOriginalTranscriptionNextToTheEdit() throws {
        let store = try HistoryStore(url: nil)
        var edited = sample("Compra:\n- huevos\n- leche", at: 1)
        edited.originalText = "Eh, compra huevos y leche, ¿vale?"
        try store.insert(edited)
        try store.insert(sample("Gracias.", at: 2))
        let rows = try store.recent()
        #expect(rows[0].originalText == nil)
        #expect(rows[1].originalText == "Eh, compra huevos y leche, ¿vale?")
    }

    @Test func upgradesADatabaseFromVersion01() throws {
        // A v0.1 history, without the original_text column.
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("dictado-\(UUID()).sqlite")
        defer { try? FileManager.default.removeItem(at: url) }
        var db: OpaquePointer?
        #expect(sqlite3_open(url.path, &db) == SQLITE_OK)
        let old = """
            CREATE TABLE dictations (id INTEGER PRIMARY KEY AUTOINCREMENT, created_at REAL NOT NULL,
              text TEXT NOT NULL, audio_seconds REAL NOT NULL, latency_ms INTEGER NOT NULL,
              app_name TEXT, app_bundle_id TEXT, language TEXT);
            INSERT INTO dictations (created_at, text, audio_seconds, latency_ms) VALUES (1, 'antiguo', 2, 500);
            """
        #expect(sqlite3_exec(db, old, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(db)

        let store = try HistoryStore(url: url)
        try store.insert(sample("nuevo", at: 2))
        let rows = try store.recent()
        #expect(rows.map(\.text) == ["nuevo", "antiguo"])
        #expect(rows[1].originalText == nil)
        // Opening it again does not try to add the column twice.
        _ = try HistoryStore(url: url)
    }

    @Test func insertAndReadBackNewestFirst() throws {
        let store = try HistoryStore(url: nil)
        try store.insert(sample("primero", at: 100))
        let second = try store.insert(sample("segundo", at: 200))
        #expect(second.id > 0)

        let rows = try store.recent()
        #expect(rows.map(\.text) == ["segundo", "primero"])
        #expect(rows[0].latencyMs == 640)
        #expect(rows[0].appBundleID == "com.example.Code")
        #expect(rows[0].createdAt == Date(timeIntervalSince1970: 200))
        #expect(try store.count() == 2)
    }

    @Test func searchMatchesTextAndAppCaseInsensitive() throws {
        let store = try HistoryStore(url: nil)
        try store.insert(sample("Revisa el componente", at: 1, app: "Code"))
        try store.insert(sample("Hola, ¿quedamos mañana?", at: 2, app: "WhatsApp"))
        #expect(try store.recent(search: "COMPONENTE").map(\.text) == ["Revisa el componente"])
        #expect(try store.recent(search: "whatsapp").count == 1)
        #expect(try store.recent(search: "   ").count == 2)
    }

    @Test func likeWildcardsAreMatchedLiterally() throws {
        let store = try HistoryStore(url: nil)
        try store.insert(sample("descuento del 50% hoy", at: 1))
        try store.insert(sample("sin porcentaje", at: 2))
        #expect(try store.recent(search: "%").map(\.text) == ["descuento del 50% hoy"])
        #expect(try store.recent(search: "_").isEmpty)
    }

    @Test func sqlInjectionIsStoredAsPlainText() throws {
        let store = try HistoryStore(url: nil)
        let nasty = "'); DROP TABLE dictations; --"
        try store.insert(sample(nasty, at: 1))
        #expect(try store.recent(search: nasty).first?.text == nasty)
        #expect(try store.count() == 1)
    }

    @Test func deleteOneAndDeleteAll() throws {
        let store = try HistoryStore(url: nil)
        let a = try store.insert(sample("a", at: 1))
        try store.insert(sample("b", at: 2))
        try store.delete(id: a.id)
        #expect(try store.recent().map(\.text) == ["b"])
        try store.deleteAll()
        #expect(try store.count() == 0)
    }

    @Test func limitIsRespected() throws {
        let store = try HistoryStore(url: nil)
        for i in 0..<10 { try store.insert(sample("n\(i)", at: Double(i))) }
        #expect(try store.recent(limit: 3).map(\.text) == ["n9", "n8", "n7"])
    }

    @Test func fileIsCreatedPrivate() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let url = dir.appendingPathComponent("history.sqlite")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = try HistoryStore(url: url)
        try store.insert(sample("persistido", at: 1))
        let perms = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        #expect(perms == 0o600)
        let reopened = try HistoryStore(url: url)
        #expect(try reopened.recent().first?.text == "persistido")
    }
}
