//
//  BiometricAppLockService.swift
//  AidokuPlatform
//
//  LocalAuthentication biometrics with PIN fallback.
//

import Foundation

#if canImport(LocalAuthentication)
import LocalAuthentication
#endif

/// Biometric app lock (Face ID / Touch ID / device owner auth) with optional PIN fallback.
public actor BiometricAppLockService: AppLockService {
    public static let enabledKey = "AppLock.enabled"

    private let pinFallback: PINAppLockService
    nonisolated(unsafe) private let defaults: UserDefaults
    private let preferDeviceOwnerAuthentication: Bool

    public init(
        secureStore: any SecureStore,
        defaults: UserDefaults = .standard,
        preferDeviceOwnerAuthentication: Bool = true
    ) {
        // UserDefaults is process-global; always use the same shared instance to avoid Sendable hops.
        self.pinFallback = PINAppLockService(store: secureStore, defaults: .standard)
        self.defaults = defaults
        self.preferDeviceOwnerAuthentication = preferDeviceOwnerAuthentication
    }

    public var isEnabled: Bool {
        defaults.bool(forKey: Self.enabledKey)
    }

    public var supportedMethod: AppLockMethod {
#if canImport(LocalAuthentication)
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            || context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        {
            return .biometrics
        }
        return .pin
#else
        return .pin
#endif
    }

    public var activeMethod: AppLockMethod {
        get async {
            guard isEnabled else { return .none }
            if supportedMethod == .biometrics {
                return .biometrics
            }
            return await pinFallback.hasPIN ? .pin : .none
        }
    }

    public var hasPIN: Bool {
        get async { await pinFallback.hasPIN }
    }

    public func setEnabled(_ enabled: Bool) async throws {
        if enabled {
            // Allow enable with biometrics even without PIN; otherwise require PIN.
            if supportedMethod != .biometrics, await !hasPIN {
                throw PlatformError.invalidPIN
            }
        }
        defaults.set(enabled, forKey: Self.enabledKey)
    }

    public func setPIN(_ pin: String?) async throws {
        try await pinFallback.setPIN(pin)
    }

    public func authenticate(reason: String) async throws -> Bool {
#if canImport(LocalAuthentication)
        let context = LAContext()
        context.localizedCancelTitle = "Cancel"

        let policy: LAPolicy = preferDeviceOwnerAuthentication
            ? .deviceOwnerAuthentication
            : .deviceOwnerAuthenticationWithBiometrics

        var error: NSError?
        guard context.canEvaluatePolicy(policy, error: &error) else {
            // Fall back to biometrics-only, then fail over to PIN caller.
            if policy == .deviceOwnerAuthentication {
                var bioError: NSError?
                if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &bioError) {
                    return try await evaluate(context: context, policy: .deviceOwnerAuthenticationWithBiometrics, reason: reason)
                }
            }
            throw PlatformError.unavailable(error?.localizedDescription ?? "Biometrics unavailable")
        }
        return try await evaluate(context: context, policy: policy, reason: reason)
#else
        throw PlatformError.unsupported("LocalAuthentication unavailable")
#endif
    }

    public func verifyPIN(_ pin: String) async throws -> Bool {
        try await pinFallback.verifyPIN(pin)
    }

#if canImport(LocalAuthentication)
    private func evaluate(context: LAContext, policy: LAPolicy, reason: String) async throws -> Bool {
        try await withCheckedThrowingContinuation { continuation in
            context.evaluatePolicy(policy, localizedReason: reason) { success, error in
                if let error {
                    let code = (error as NSError).code
                    if code == LAError.userCancel.rawValue || code == LAError.appCancel.rawValue {
                        continuation.resume(throwing: PlatformError.cancelled)
                    } else if code == LAError.userFallback.rawValue {
                        continuation.resume(returning: false)
                    } else {
                        continuation.resume(throwing: PlatformError.authenticationFailed)
                    }
                } else {
                    continuation.resume(returning: success)
                }
            }
        }
    }
#endif
}

/// Factory that prefers biometrics when `LocalAuthentication` is present.
public enum AppLockServiceFactory {
    public static func live(secureStore: any SecureStore) -> any AppLockService {
#if canImport(LocalAuthentication)
        return BiometricAppLockService(secureStore: secureStore)
#else
        return PINAppLockService(store: secureStore)
#endif
    }

    public static func null() -> any AppLockService {
        NullAppLockService()
    }
}
