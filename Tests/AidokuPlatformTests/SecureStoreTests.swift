//
//  SecureStoreTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class SecureStoreTests: XCTestCase {
    func testNullSecureStoreRoundTrip() async throws {
        let store = NullSecureStore()
        try await store.setString("token-value", forKey: "oauth.anilist")
        let value = try await store.string(forKey: "oauth.anilist")
        XCTAssertEqual(value, "token-value")
        XCTAssertTrue(try await store.contains("oauth.anilist"))
        try await store.removeValue(forKey: "oauth.anilist")
        XCTAssertNil(try await store.string(forKey: "oauth.anilist"))
    }

    func testNullSecureStoreRemoveAll() async throws {
        let store = NullSecureStore()
        try await store.setData(Data([1, 2, 3]), forKey: "a")
        try await store.setData(Data([4]), forKey: "b")
        try await store.removeAll()
        XCTAssertFalse(try await store.contains("a"))
        XCTAssertFalse(try await store.contains("b"))
    }

    func testFileEncryptedSecureStoreRoundTrip() async throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuPlatformTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        let store = FileEncryptedSecureStore(directory: temp)
        let payload = Data("super-secret".utf8)
        try await store.setData(payload, forKey: "refresh_token")
        let read = try await store.data(forKey: "refresh_token")
        XCTAssertEqual(read, payload)

        try await store.setData(nil, forKey: "refresh_token")
        XCTAssertNil(try await store.data(forKey: "refresh_token"))
    }

    func testFileEncryptedSecureStoreSanitizesKeys() async throws {
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuPlatformTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temp) }

        let store = FileEncryptedSecureStore(directory: temp)
        try await store.setString("x", forKey: "../../evil/key name")
        XCTAssertEqual(try await store.string(forKey: "../../evil/key name"), "x")
    }
}
