//
//  PINAppLockService.swift
//  AidokuPlatform
//
//  PIN-based lock stored via SecureStore (used when biometrics are unavailable).
//

import Foundation

#if canImport(CryptoKit)
import CryptoKit
#endif

/// PIN lock that stores a salted hash in a ``SecureStore``.
public actor PINAppLockService: AppLockService {
    public static let enabledKey = "AppLock.enabled"
    public static let pinHashKey = "AppLock.pinHash"
    public static let pinSaltKey = "AppLock.pinSalt"

    private let store: any SecureStore
    /// UserDefaults is process-global; isolated access is still funneled through this actor.
    nonisolated(unsafe) private let defaults: UserDefaults

    public init(store: any SecureStore, defaults: UserDefaults = .standard) {
        self.store = store
        self.defaults = defaults
    }

    public var isEnabled: Bool {
        defaults.bool(forKey: Self.enabledKey)
    }

    public var supportedMethod: AppLockMethod { .pin }

    public var activeMethod: AppLockMethod {
        get async {
            guard isEnabled else { return .none }
            return await hasPIN ? .pin : .none
        }
    }

    public var hasPIN: Bool {
        get async {
            (try? await store.data(forKey: Self.pinHashKey)) != nil
        }
    }

    public func setEnabled(_ enabled: Bool) async throws {
        if enabled {
            guard await hasPIN else {
                throw PlatformError.invalidPIN
            }
        }
        defaults.set(enabled, forKey: Self.enabledKey)
    }

    public func setPIN(_ pin: String?) async throws {
        if let pin {
            guard pin.count >= 4 else {
                throw PlatformError.invalidPIN
            }
            let salt = Self.randomSalt()
            let hash = Self.hash(pin: pin, salt: salt)
            try await store.setData(salt, forKey: Self.pinSaltKey)
            try await store.setData(hash, forKey: Self.pinHashKey)
        } else {
            try await store.removeValue(forKey: Self.pinSaltKey)
            try await store.removeValue(forKey: Self.pinHashKey)
            defaults.set(false, forKey: Self.enabledKey)
        }
    }

    public func authenticate(reason: String) async throws -> Bool {
        // PIN service cannot present UI for biometrics.
        throw PlatformError.unsupported("PINAppLockService does not support biometric authenticate(); use verifyPIN")
    }

    public func verifyPIN(_ pin: String) async throws -> Bool {
        guard let salt = try await store.data(forKey: Self.pinSaltKey),
              let expected = try await store.data(forKey: Self.pinHashKey)
        else {
            return false
        }
        let actual = Self.hash(pin: pin, salt: salt)
        return constantTimeEquals(actual, expected)
    }

    // MARK: - Hashing

    private static func hash(pin: String, salt: Data) -> Data {
        var material = salt
        material.append(Data(pin.utf8))
#if canImport(CryptoKit)
        let digest = SHA256.hash(data: material)
        return Data(digest)
#else
        // FNV-1a 256-bit-ish expansion when CryptoKit is missing (not for high-security deployments).
        var h1: UInt64 = 0xcbf29ce484222325
        var h2: UInt64 = 0x100000001b3
        var h3: UInt64 = 0xcbf29ce484222325 ^ 0xdeadbeef
        var h4: UInt64 = 0x100000001b3 ^ 0xbadc0ffe
        for byte in material {
            h1 ^= UInt64(byte); h1 &*= 0x100000001b3
            h2 ^= UInt64(byte &+ 1); h2 &*= 0x100000001b3
            h3 ^= UInt64(byte &+ 3); h3 &*= 0x100000001b3
            h4 ^= UInt64(byte &+ 7); h4 &*= 0x100000001b3
        }
        var out = Data()
        withUnsafeBytes(of: h1.bigEndian) { out.append(contentsOf: $0) }
        withUnsafeBytes(of: h2.bigEndian) { out.append(contentsOf: $0) }
        withUnsafeBytes(of: h3.bigEndian) { out.append(contentsOf: $0) }
        withUnsafeBytes(of: h4.bigEndian) { out.append(contentsOf: $0) }
        return out
#endif
    }

    private static func randomSalt(count: Int = 16) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        var generator = SystemRandomNumberGenerator()
        for i in bytes.indices {
            bytes[i] = UInt8.random(in: 0...255, using: &generator)
        }
        return Data(bytes)
    }

    private func constantTimeEquals(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for i in a.indices {
            diff |= a[i] ^ b[i]
        }
        return diff == 0
    }
}
