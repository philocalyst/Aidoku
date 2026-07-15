//
//  BackupRoundTripTests.swift
//  AidokuBackupTests
//

import AidokuBackup
import XCTest

final class BackupRoundTripTests: XCTestCase {
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuBackupTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: - Synthetic fixture

    private func makeSyntheticBackup() -> Backup {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        return Backup(
            library: [
                BackupLibraryManga(
                    lastOpened: now,
                    lastUpdated: now,
                    lastUpdatedChapters: now,
                    lastChapter: nil,
                    lastRead: Date(timeIntervalSince1970: 1_699_990_000),
                    dateAdded: Date(timeIntervalSince1970: 1_699_000_000),
                    categories: ["Reading"],
                    mangaId: "manga-1",
                    sourceId: "local"
                ),
            ],
            history: [
                BackupHistory(
                    dateRead: Date(timeIntervalSince1970: 1_699_990_000),
                    sourceId: "local",
                    chapterId: "ch-1",
                    mangaId: "manga-1",
                    progress: 12,
                    total: 20,
                    completed: false
                ),
            ],
            manga: [
                BackupManga(
                    id: "manga-1",
                    sourceId: "local",
                    title: "Test Series",
                    author: "Author",
                    desc: "A synthetic manga for round-trip tests.",
                    tags: ["Action", "Adventure"],
                    cover: "https://example.com/cover.png",
                    status: 1,
                    nsfw: 0,
                    viewer: 0,
                    neverUpdate: false,
                    chapterFlags: 0,
                    langFilter: "en",
                    scanlatorFilter: [],
                    editedKeys: 0
                ),
            ],
            chapters: [
                BackupChapter(
                    sourceId: "local",
                    mangaId: "manga-1",
                    id: "ch-1",
                    title: "Chapter 1",
                    lang: "en",
                    chapter: 1,
                    volume: 1,
                    dateUploaded: Date(timeIntervalSince1970: 1_698_000_000),
                    locked: false,
                    sourceOrder: 0
                ),
            ],
            trackItems: [
                BackupTrackItem(
                    id: "track-1",
                    trackerId: "anilist",
                    mangaId: "manga-1",
                    sourceId: "local",
                    title: "Test Series",
                    chapterOffset: 0
                ),
            ],
            readingSessions: [
                BackupReadingSession(
                    pagesRead: 8,
                    startDate: Date(timeIntervalSince1970: 1_699_980_000),
                    endDate: Date(timeIntervalSince1970: 1_699_983_600),
                    sourceId: "local",
                    mangaId: "manga-1",
                    chapterId: "ch-1"
                ),
            ],
            updates: [
                BackupUpdate(
                    date: Date(timeIntervalSince1970: 1_699_900_000),
                    viewed: false,
                    sourceId: "local",
                    mangaId: "manga-1",
                    chapterId: "ch-1"
                ),
            ],
            categories: [
                BackupCategory(title: "Reading", sort: 0, group: false),
            ],
            sources: [
                BackupSource(id: "local"),
                BackupSource(id: "custom.source", apiVersion: "0.7", config: Data("some-config".utf8)),
            ],
            sourceLists: ["https://example.com/sources.json"],
            settings: [
                "General.incognito": .bool(false),
                "Reader.skipDuplicates": .bool(true),
                "Library.opensReaderView": .bool(true),
                "Downloads.compress": .bool(false),
            ],
            date: now,
            name: "synthetic-minimal",
            automatic: false,
            version: "0.8.4"
        )
    }

    func testBinaryPlistRoundTrip() throws {
        let original = makeSyntheticBackup()
        let data = try original.encodeBinaryPlist()
        let decoded = Backup.decode(data: data)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.name, original.name)
        XCTAssertEqual(decoded?.manga?.first?.title, "Test Series")
        XCTAssertEqual(decoded?.library?.first?.mangaId, "manga-1")
        XCTAssertEqual(decoded?.chapters?.count, 1)
        XCTAssertEqual(decoded?.history?.first?.progress, 12)
        XCTAssertEqual(decoded?.trackItems?.first?.trackerId, "anilist")
        XCTAssertEqual(decoded?.categories?.first?.title, "Reading")
        XCTAssertEqual(decoded?.sourceLists?.first, "https://example.com/sources.json")
        XCTAssertEqual(decoded?.settings?["Reader.skipDuplicates"]?.boolValue, true)
        // Source without config encodes as bare string; with config as object.
        XCTAssertEqual(decoded?.sources?.count, 2)
        XCTAssertEqual(decoded?.sources?.first?.id, "local")
        XCTAssertNil(decoded?.sources?.first?.config)
        XCTAssertEqual(decoded?.sources?.last?.apiVersion, "0.7")
        XCTAssertEqual(decoded?.sources?.last?.config, Data("some-config".utf8))
    }

    func testJSONRoundTripWithSecondsSince1970() throws {
        let original = makeSyntheticBackup()
        let data = try original.encodeJSON()
        let decoded = Backup.decode(data: data)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded?.date.timeIntervalSince1970, original.date.timeIntervalSince1970)
        XCTAssertEqual(decoded?.manga?.first?.id, "manga-1")
        XCTAssertEqual(decoded?.readingSessions?.first?.pagesRead, 8)
        XCTAssertEqual(decoded?.updates?.first?.viewed, false)
    }

    func testJSONFixtureFileRoundTrip() throws {
        let fixtureURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/synthetic_minimal.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fixtureURL.path), "fixture missing at \(fixtureURL.path)")

        let data = try Data(contentsOf: fixtureURL)
        let decoded = Backup.decode(data: data)
        XCTAssertNotNil(decoded, "JSON fixture should decode via JSON fallback")
        XCTAssertEqual(decoded?.name, "synthetic-minimal")
        XCTAssertEqual(decoded?.manga?.count, 1)
        XCTAssertEqual(decoded?.sources?.count, 2)

        // Re-encode as binary plist and decode again.
        let plist = try XCTUnwrap(decoded).encodeBinaryPlist()
        let again = Backup.decode(data: plist)
        XCTAssertEqual(again?.name, "synthetic-minimal")
        XCTAssertEqual(again?.chapters?.first?.id, "ch-1")
    }

    func testLegacyCategoryStringDecoding() throws {
        let json = """
        {"date":1700000000,"categories":["Reading","Planning"],"version":"0.6"}
        """.data(using: .utf8)!
        let backup = Backup.decode(data: json)
        XCTAssertEqual(backup?.categories?.map(\.title), ["Reading", "Planning"])
        XCTAssertNil(backup?.categories?.first?.sort)
    }

    func testLegacySourceStringDecoding() throws {
        let json = """
        {"date":1700000000,"sources":["local","komga"],"version":"0.6"}
        """.data(using: .utf8)!
        let backup = Backup.decode(data: json)
        XCTAssertEqual(backup?.sources?.map(\.id), ["local", "komga"])
    }

    // MARK: - Service create / restore / list / delete

    func testServiceCreateSaveListDelete() async throws {
        let service = BackupService(directory: directory)
        let store = InMemoryBackupStore()
        await storeSeed(store)

        let url = try await service.saveNewBackup(
            name: "unit-test",
            options: .all,
            provider: store
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(url.pathExtension, "aib")

        let listed = await service.list()
        XCTAssertEqual(listed.count, 1)

        let loaded = await service.load(url: url)
        XCTAssertEqual(loaded?.name, "unit-test")
        XCTAssertEqual(loaded?.manga?.count, 1)
        XCTAssertEqual(loaded?.settings?["General.incognito"]?.boolValue, false)

        try await service.delete(url: url)
        XCTAssertTrue(await service.list().isEmpty)
    }

    func testSelectiveBackupOptions() async throws {
        let service = BackupService(directory: directory)
        let store = InMemoryBackupStore()
        await storeSeed(store)

        let backup = try await service.createBackup(
            name: "lib-only",
            options: .libraryOnly,
            provider: store
        )
        XCTAssertEqual(backup.manga?.count, 1)
        XCTAssertEqual(backup.library?.count, 1)
        XCTAssertEqual(backup.categories?.count, 1)
        XCTAssertTrue(backup.history?.isEmpty ?? true)
        XCTAssertTrue(backup.chapters?.isEmpty ?? true)
        XCTAssertTrue(backup.trackItems?.isEmpty ?? true)
        XCTAssertNil(backup.settings)
        XCTAssertTrue(backup.sourceLists?.isEmpty ?? true)
    }

    func testRestoreRoundTripViaInMemoryStore() async throws {
        let service = BackupService(directory: directory)
        let source = InMemoryBackupStore()
        await storeSeed(source)

        let backup = try await service.createBackup(options: .all, provider: source)
        let target = InMemoryBackupStore()
        try await service.restore(from: backup, using: target)

        let manga = try await target.manga()
        let history = try await target.history()
        let chapters = try await target.chapters()
        let lists = try await target.sourceLists()

        XCTAssertEqual(manga.count, 1)
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(chapters.count, 1)
        XCTAssertEqual(lists, ["https://example.com/sources.json"])
    }

    func testImportBackupCopiesFile() async throws {
        let service = BackupService(directory: directory)
        let backup = makeSyntheticBackup()
        let external = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-\(UUID().uuidString).aib")
        try backup.encodeBinaryPlist().write(to: external)
        defer { try? FileManager.default.removeItem(at: external) }

        let imported = try await service.importBackup(from: external)
        XCTAssertTrue(FileManager.default.fileExists(atPath: imported.path))
        XCTAssertEqual(await service.list().count, 1)
    }

    func testAutoBackupCleanupKeepsNewest() async throws {
        let service = BackupService(directory: directory)
        for i in 0..<6 {
            var backup = makeSyntheticBackup()
            backup.automatic = true
            backup.date = Date(timeIntervalSince1970: 1_700_000_000 + Double(i) * 1000)
            backup.name = "auto-\(i)"
            _ = try await service.save(backup: backup)
        }
        try await service.cleanUpAutoBackups(maxCount: 4)
        let remaining = await service.list()
        XCTAssertEqual(remaining.count, 4)
    }

    func testWriteFixturesToDisk() throws {
        // Produce a binary fixture alongside the JSON for manual inspection / CI artifacts.
        let fixturesDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures", isDirectory: true)
        try FileManager.default.createDirectory(at: fixturesDir, withIntermediateDirectories: true)

        let backup = makeSyntheticBackup()
        let aibURL = fixturesDir.appendingPathComponent("synthetic_minimal.aib")
        try backup.encodeBinaryPlist().write(to: aibURL, options: .atomic)
        XCTAssertTrue(FileManager.default.fileExists(atPath: aibURL.path))

        // Also mirror JSON (stable, sorted keys).
        let jsonURL = fixturesDir.appendingPathComponent("synthetic_minimal.generated.json")
        try backup.encodeJSON().write(to: jsonURL, options: .atomic)

        // Round-trip the written .aib
        let reloaded = Backup.load(from: aibURL)
        XCTAssertEqual(reloaded?.name, "synthetic-minimal")
    }

    // MARK: - Helpers

    private func storeSeed(_ store: InMemoryBackupStore) async {
        let backup = makeSyntheticBackup()
        await store.restoreSeed(backup)
    }
}

extension InMemoryBackupStore {
    func restoreSeed(_ backup: Backup) {
        library = backup.library ?? []
        historyItems = backup.history ?? []
        mangaItems = backup.manga ?? []
        chapterItems = backup.chapters ?? []
        tracks = backup.trackItems ?? []
        sessions = backup.readingSessions ?? []
        updateItems = backup.updates ?? []
        categoryItems = backup.categories ?? []
        sourceItems = backup.sources ?? []
        lists = backup.sourceLists ?? []
        settings = backup.settings ?? [:]
        version = backup.version ?? "test"
    }
}
