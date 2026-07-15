//
//  KeychainSecureStore.swift
//  AidokuPlatform
//
//  Apple Keychain-backed SecureStore (`#if canImport(Security)`).
//

import Foundation

#if canImport(Security)
import Security

/// Secure store backed by the system Keychain (iOS / macOS / tvOS / watchOS).
public actor KeychainSecureStore: SecureStore {
    public let service: String
    public let accessGroup: String?

    public init(service: String = "xyz.skitty.Aidoku", accessGroup: String? = nil) {
        self.service = service
        self.accessGroup = accessGroup
    }

    public func data(forKey key: String) async throws -> Data? {
        var query = baseQuery(account: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        switch status {
        case errSecSuccess:
            return item as? Data
        case errSecItemNotFound:
            return nil
        default:
            throw PlatformError.secureStore("Keychain read failed (\(status)) for \(key)")
        }
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        if let data {
            let existing = try await self.data(forKey: key)
            if existing != nil {
                let update: [String: Any] = [kSecValueData as String: data]
                let status = SecItemUpdate(baseQuery(account: key) as CFDictionary, update as CFDictionary)
                guard status == errSecSuccess else {
                    throw PlatformError.secureStore("Keychain update failed (\(status)) for \(key)")
                }
            } else {
                var query = baseQuery(account: key)
                query[kSecValueData as String] = data
                query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
                let status = SecItemAdd(query as CFDictionary, nil)
                guard status == errSecSuccess else {
                    throw PlatformError.secureStore("Keychain add failed (\(status)) for \(key)")
                }
            }
        } else {
            try await removeValue(forKey: key)
        }
    }

    public func removeValue(forKey key: String) async throws {
        let status = SecItemDelete(baseQuery(account: key) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw PlatformError.secureStore("Keychain delete failed (\(status)) for \(key)")
        }
    }

    public func contains(_ key: String) async throws -> Bool {
        try await data(forKey: key) != nil
    }

    public func removeAll() async throws {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw PlatformError.secureStore("Keychain removeAll failed (\(status))")
        }
    }

    private func baseQuery(account: String) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }
}

#else

/// Placeholder when Security.framework is unavailable.
public actor KeychainSecureStore: SecureStore {
    public init(service: String = "xyz.skitty.Aidoku", accessGroup: String? = nil) {}

    public func data(forKey key: String) async throws -> Data? {
        throw PlatformError.unsupported("KeychainSecureStore requires Security.framework")
    }

    public func setData(_ data: Data?, forKey key: String) async throws {
        throw PlatformError.unsupported("KeychainSecureStore requires Security.framework")
    }

    public func removeValue(forKey key: String) async throws {
        throw PlatformError.unsupported("KeychainSecureStore requires Security.framework")
    }

    public func contains(_ key: String) async throws -> Bool {
        throw PlatformError.unsupported("KeychainSecureStore requires Security.framework")
    }

    public func removeAll() async throws {
        throw PlatformError.unsupported("KeychainSecureStore requires Security.framework")
    }
}

#endif
