//
//  FileEncryptedSecureStore.swift
//  AidokuPlatform
//
//  File-backed secure store for non-Keychain platforms (Linux / Windows).
//
//  Encryption model
//  ----------------
//  When CryptoKit is available (`#if canImport(CryptoKit)`), values are sealed
//  with AES-GCM using a 256-bit master key stored in a sibling key file with
//  restrictive permissions (best-effort `0o600` on POSIX).
//
//  When CryptoKit is **not** available, values are stored as opaque blobs with
//  a version header and restricted file permissions only. This is **not**
//  cryptographic protection — wire `swift-crypto` (CryptoKit-compatible) into
//  the package for production Linux/Windows builds.
//

import Foundation

#if canImport(CryptoKit)
import CryptoKit
#endif

/// File-backed encrypted (or permission-restricted) secret store.
public actor FileEncryptedSecureStore: SecureStore {
    public let directory: URL
    private let fileManager: FileManager
    private let masterKeyURL: URL
    private let valuesDirectory: URL

    private static let fileVersion: UInt8 = 1
    private static let magic = Data("ADKS".utf8) // Aidoku Secure

    public init(directory: URL, fileManager: FileManager = .default) {
        self.directory = directory
        self.fileManager = fileManager
        self.masterKeyURL = directory.appendingPathComponent(".master.key", isDirectory: false)
        self.valuesDirectory = directory.appendingPathComponent("values", isDirectory: true)
        if !fileManager.fileExists(atPath: valuesDirectory.path) {
            try? fileManager.createDirectory(at: valuesDirectory, withIntermediateDirectories: true)
        }
    }

    /// Convenience under Application Support / SecureStore.
    public init(paths: AppPaths, fileManager: FileManager = .default) {
        let dir = paths.supportSubdirectory("SecureStore", fileManager: fileManager)
        self.init(directory: dir, fileManager: fileManager)
    }

    public func data(forKey key: String) async throws -> Data? {
        let url = try fileURL(for: key)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        let blob = try Data(contentsOf: url)
        return try decrypt(blob)
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        if let data {
            let url = try fileURL(for: key)
            let sealed = try encrypt(data)
            try sealed.write(to: url, options: .atomic)
            Self.restrictPermissions(at: url)
        } else {
            try await removeValue(forKey: key)
        }
    }

    public func removeValue(forKey key: String) async throws {
        let url = try fileURL(for: key)
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    public func contains(_ key: String) async throws -> Bool {
        let url = try fileURL(for: key)
        return fileManager.fileExists(atPath: url.path)
    }

    public func removeAll() async throws {
        if fileManager.fileExists(atPath: valuesDirectory.path) {
            try fileManager.removeItem(at: valuesDirectory)
            try fileManager.createDirectory(at: valuesDirectory, withIntermediateDirectories: true)
        }
    }

    // MARK: - Paths

    private func fileURL(for key: String) throws -> URL {
        let safe = Self.sanitizedFileName(key)
        guard !safe.isEmpty else {
            throw PlatformError.secureStore("Invalid key")
        }
        return valuesDirectory.appendingPathComponent(safe, isDirectory: false)
    }

    private static func sanitizedFileName(_ key: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        let cleaned = key.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let name = String(cleaned)
        // Avoid collisions / path tricks; hash long keys.
        if name.count > 80 || name != key {
            return stableName(for: key)
        }
        return name
    }

    private static func stableName(for key: String) -> String {
        let data = Data(key.utf8)
#if canImport(CryptoKit)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
#else
        // FNV-1a 64-bit fallback name when CryptoKit is missing.
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in data {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return String(format: "%016llx", hash)
#endif
    }

    // MARK: - Crypto

    private func encrypt(_ plain: Data) throws -> Data {
#if canImport(CryptoKit)
        let key = try masterSymmetricKey()
        let sealed = try AES.GCM.seal(plain, using: key)
        guard let combined = sealed.combined else {
            throw PlatformError.secureStore("AES-GCM seal failed")
        }
        var out = Self.magic
        out.append(Self.fileVersion)
        out.append(0x01) // scheme: AES-GCM
        out.append(combined)
        return out
#else
        var out = Self.magic
        out.append(Self.fileVersion)
        out.append(0x00) // scheme: plaintext + permissions only
        out.append(plain)
        return out
#endif
    }

    private func decrypt(_ blob: Data) throws -> Data {
        guard blob.count >= 6, blob.prefix(4) == Self.magic else {
            throw PlatformError.secureStore("Corrupt secure store blob")
        }
        let version = blob[4]
        guard version == Self.fileVersion else {
            throw PlatformError.secureStore("Unsupported secure store version \(version)")
        }
        let scheme = blob[5]
        let payload = blob.dropFirst(6)

        switch scheme {
        case 0x00:
            return Data(payload)
#if canImport(CryptoKit)
        case 0x01:
            let key = try masterSymmetricKey()
            let box = try AES.GCM.SealedBox(combined: Data(payload))
            return try AES.GCM.open(box, using: key)
#endif
        default:
            throw PlatformError.secureStore("Unknown encryption scheme \(scheme)")
        }
    }

#if canImport(CryptoKit)
    private func masterSymmetricKey() throws -> SymmetricKey {
        if fileManager.fileExists(atPath: masterKeyURL.path) {
            let raw = try Data(contentsOf: masterKeyURL)
            guard raw.count == 32 else {
                throw PlatformError.secureStore("Invalid master key length")
            }
            return SymmetricKey(data: raw)
        }
        var bytes = [UInt8](repeating: 0, count: 32)
        var generator = SystemRandomNumberGenerator()
        for i in bytes.indices {
            bytes[i] = UInt8.random(in: 0...255, using: &generator)
        }
        let data = Data(bytes)
        try data.write(to: masterKeyURL, options: .atomic)
        Self.restrictPermissions(at: masterKeyURL)
        return SymmetricKey(data: data)
    }
#endif

    private static func restrictPermissions(at url: URL) {
#if os(Linux) || os(macOS)
        try? FileManager.default.setAttributes(
            [.posixPermissions: 0o600],
            ofItemAtPath: url.path
        )
#elseif os(Windows)
        // Best-effort: hide the file from casual browsing. Full ACL lockdown
        // requires Win32 security APIs not available in pure Foundation.
        var values = URLResourceValues()
        values.isHidden = true
        var mutable = url
        try? mutable.setResourceValues(values)
#endif
    }
}
