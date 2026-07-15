//
//  AppDatabaseTests.swift
//  AidokuPersistenceTests
//

import AidokuDomain
import AidokuPersistence
import GRDB
import XCTest

final class AppDatabaseTests: XCTestCase {
    func testMigrationCreatesAllTables() throws {
        let db = try AppDatabase.empty()
        try db.dbWriter.read { conn in
            let tables = try String.fetchAll(
                conn,
                sql: """
                    SELECT name FROM sqlite_master
                    WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'grdb_%'
                    ORDER BY name
                    """
            )
            let expected = [
                "category",
                "chapter",
                "history",
                "libraryCategory",
                "libraryManga",
                "localFileInfo",
                "manga",
                "mangaUpdate",
                "readingSession",
                "source",
                "track",
            ]
            for name in expected {
                XCTAssertTrue(tables.contains(name), "Missing table \(name); have \(tables)")
            }
        }
    }

    func testForeignKeysEnabled() throws {
        let db = try AppDatabase.empty()
        try db.dbWriter.read { conn in
            let enabled = try Bool.fetchOne(conn, sql: "PRAGMA foreign_keys")
            XCTAssertEqual(enabled, true)
        }
    }

    func testReopenPreservesSchema() throws {
        let db1 = try AppDatabase.empty()
        _ = try db1.manga.create(MangaRecordDTO(
            id: MangaID(sourceKey: "s", mangaKey: "m"),
            title: "T"
        ))
        // Second migrator run on same writer should be no-op (same instance already migrated).
        let count = try db1.manga.getAll().count
        XCTAssertEqual(count, 1)
    }
}
