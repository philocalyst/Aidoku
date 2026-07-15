//
//  NullAppLockService.swift
//  AidokuPlatform
//

import Foundation

/// Always-unlocked app lock for tests.
public actor NullAppLockService: AppLockService {
    public private(set) var isEnabled: Bool
    public var authenticateResult: Bool
    private var pin: String?

    public init(isEnabled: Bool = false, authenticateResult: Bool = true) {
        self.isEnabled = isEnabled
        self.authenticateResult = authenticateResult
    }

    public var supportedMethod: AppLockMethod { .none }
    public var activeMethod: AppLockMethod { isEnabled ? (pin != nil ? .pin : .none) : .none }
    public var hasPIN: Bool { pin != nil }

    public func setEnabled(_ enabled: Bool) async throws {
        isEnabled = enabled
    }

    public func setPIN(_ pin: String?) async throws {
        self.pin = pin
    }

    public func authenticate(reason: String) async throws -> Bool {
        authenticateResult
    }

    public func verifyPIN(_ pin: String) async throws -> Bool {
        self.pin == pin
    }
}
