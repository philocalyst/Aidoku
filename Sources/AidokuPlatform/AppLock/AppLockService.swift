//
//  AppLockService.swift
//  AidokuPlatform
//
//  Biometrics when LocalAuthentication is available; otherwise PIN store.
//

import Foundation

public enum AppLockMethod: String, Sendable, Hashable, Codable {
    case biometrics
    case pin
    case none
}

/// Application lock / privacy gate.
public protocol AppLockService: Sendable {
    /// Whether the lock is currently enabled by the user.
    var isEnabled: Bool { get async }

    /// Best available method on this platform / configuration.
    var supportedMethod: AppLockMethod { get async }

    /// Active method (may fall back to PIN when biometrics unavailable).
    var activeMethod: AppLockMethod { get async }

    func setEnabled(_ enabled: Bool) async throws

    /// Store or clear a PIN (required when using PIN method).
    func setPIN(_ pin: String?) async throws

    /// Whether a PIN is currently stored.
    var hasPIN: Bool { get async }

    /// Prompt for biometrics / device owner auth when available.
    func authenticate(reason: String) async throws -> Bool

    /// Verify a PIN against the stored hash.
    func verifyPIN(_ pin: String) async throws -> Bool
}

public extension AppLockService {
    /// Authenticate using the active method. For PIN, pass `pin:`.
    func unlock(reason: String, pin: String? = nil) async throws -> Bool {
        switch await activeMethod {
        case .biometrics:
            return try await authenticate(reason: reason)
        case .pin:
            guard let pin else { return false }
            return try await verifyPIN(pin)
        case .none:
            return true
        }
    }
}
