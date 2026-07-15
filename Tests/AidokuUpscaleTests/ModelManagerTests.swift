//
//  ModelManagerTests.swift
//  AidokuUpscaleTests
//

import AidokuUpscale
import XCTest

private struct MockHTTPClient: HTTPClient {
    var handlers: [String: (Data, URLResponse)] = [:]
    var errorURLSubstrings: [String] = []

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let urlString = request.url?.absoluteString ?? ""
        if errorURLSubstrings.contains(where: { urlString.contains($0) }) {
            throw UpscaleError.network("mock failure for \(urlString)")
        }
        if let match = handlers.first(where: { urlString.contains($0.key) }) {
            return match.value
        }
        throw UpscaleError.network("no mock handler for \(urlString)")
    }
}

final class ModelManagerTests: XCTestCase {
    private var tempDir: URL!
    private var preferences: InMemoryPreferenceStore!

    override func setUp() async throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuUpscaleTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        preferences = InMemoryPreferenceStore()
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testInstalledModelsEmptyInitially() async throws {
        let manager = ModelManager(
            modelsDirectory: tempDir,
            http: MockHTTPClient(),
            preferences: preferences
        )
        let installed = try await manager.installedModels()
        XCTAssertTrue(installed.isEmpty)
    }

    func testDownloadAndListModel() async throws {
        let list = ModelList(models: [
            ModelInfo(
                name: "Test Model",
                type: "multiarray",
                config: [
                    "scale": .int(2),
                    "blockSize": .int(64),
                ],
                file: "test.mlmodel",
                size: 4
            )
        ])
        let listData = try JSONEncoder().encode(list)
        let modelBytes = Data("fake-mlmodel".utf8)

        var client = MockHTTPClient()
        client.handlers = [
            "models.json": (
                listData,
                HTTPURLResponse(
                    url: ModelManager.defaultModelListURL,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!
            ),
            "test.mlmodel": (
                modelBytes,
                HTTPURLResponse(
                    url: URL(string: "http://upscale.aidoku.app/test.mlmodel")!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!
            ),
        ]

        let manager = ModelManager(
            modelsDirectory: tempDir,
            http: client,
            preferences: preferences
        )

        let available = try await manager.availableModels(osMajorVersion: 99)
        XCTAssertEqual(available.count, 1)
        XCTAssertEqual(available.first?.name, "Test Model")

        try await manager.downloadModel(available[0])

        let installed = try await manager.installedModels()
        XCTAssertEqual(installed.count, 1)
        XCTAssertEqual(installed[0].file, "test.mlmodel")
        XCTAssertEqual(installed[0].name, "Test Model")
        XCTAssertEqual(installed[0].type, "multiarray")

        // File exists on disk
        let fileURL = tempDir.appendingPathComponent("test.mlmodel")
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))

        // After install, available list excludes it
        let availableAfter = try await manager.availableModels(osMajorVersion: 99)
        XCTAssertTrue(availableAfter.isEmpty)
    }

    func testEnableAndRemoveModel() async throws {
        let modelBytes = Data("fake".utf8)
        let fileURL = tempDir.appendingPathComponent("gone.mlmodel")
        try modelBytes.write(to: fileURL)

        let meta = ModelInfo(name: "Gone", type: "image", file: "gone.mlmodel")
        let metaURL = tempDir.appendingPathComponent("gone.mlmodel.json")
        try JSONEncoder().encode(meta).write(to: metaURL)

        let manager = ModelManager(
            modelsDirectory: tempDir,
            http: MockHTTPClient(),
            preferences: preferences
        )

        await manager.setEnabledModel(fileName: "gone.mlmodel")
        let enabled = await manager.enabledModelFileName()
        XCTAssertEqual(enabled, "gone.mlmodel")

        try await manager.removeModel(withFile: "gone.mlmodel")
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: metaURL.path))

        let enabledAfter = await manager.enabledModelFileName()
        XCTAssertNil(enabledAfter)
        let installed = try await manager.installedModels()
        XCTAssertTrue(installed.isEmpty)
    }

    func testAvailableModelsFiltersUnsupportedType() async throws {
        let list = ModelList(models: [
            ModelInfo(name: "Bad", type: "onnx", file: "bad.onnx"),
            ModelInfo(name: "Good", type: "image", file: "good.mlmodel"),
        ])
        var client = MockHTTPClient()
        client.handlers = [
            "models.json": (
                try JSONEncoder().encode(list),
                HTTPURLResponse(
                    url: ModelManager.defaultModelListURL,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )!
            ),
        ]

        let manager = ModelManager(
            modelsDirectory: tempDir,
            http: client,
            preferences: preferences
        )
        let available = try await manager.availableModels(osMajorVersion: 99)
        XCTAssertEqual(available.map(\.name), ["Good"])
    }

    func testFactoryDefaultIsNullWithoutManager() {
        let engine = UpscaleEngineFactory.makeDefault()
        XCTAssertTrue(engine is NullUpscaleEngine)
    }
}
