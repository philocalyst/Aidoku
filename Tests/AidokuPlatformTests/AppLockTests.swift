//
//  AppLockTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class AppLockTests: XCTestCase {
    func testNullAppLockUnlocks() async throws {
        let lock = NullAppLockService(isEnabled: true, authenticateResult: true)
        try await lock.setPIN("1234")
        XCTAssertTrue(try await lock.verifyPIN("1234"))
        XCTAssertFalse(try await lock.verifyPIN("0000"))
        XCTAssertTrue(try await lock.authenticate(reason: "test"))
    }

    func testPINAppLockServiceHashAndVerify() async throws {
        let store = NullSecureStore()
        let suiteName = "AidokuPlatformTests.AppLock.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let lock = PINAppLockService(store: store, defaults: defaults)
        try await lock.setPIN("2468")
        XCTAssertTrue(await lock.hasPIN)
        XCTAssertTrue(try await lock.verifyPIN("2468"))
        XCTAssertFalse(try await lock.verifyPIN("0000"))

        try await lock.setEnabled(true)
        XCTAssertTrue(await lock.isEnabled)

        try await lock.setPIN(nil)
        XCTAssertFalse(await lock.hasPIN)
        XCTAssertFalse(await lock.isEnabled)
    }

    func testPINRequiresMinimumLength() async {
        let lock = PINAppLockService(store: NullSecureStore())
        do {
            try await lock.setPIN("12")
            XCTFail("Expected invalidPIN")
        } catch let error as PlatformError {
            XCTAssertEqual(error, .invalidPIN)
        } catch {
            XCTFail("Unexpected \(error)")
        }
    }

    func testEnableWithoutPINFails() async {
        let suiteName = "AidokuPlatformTests.AppLock.enable.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let lock = PINAppLockService(store: NullSecureStore(), defaults: defaults)
        do {
            try await lock.setEnabled(true)
            XCTFail("Expected invalidPIN")
        } catch let error as PlatformError {
            XCTAssertEqual(error, .invalidPIN)
        } catch {
            XCTFail("Unexpected \(error)")
        }
    }

    func testUnlockHelperWithPIN() async throws {
        let store = NullSecureStore()
        let suiteName = "AidokuPlatformTests.AppLock.unlock.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let lock = PINAppLockService(store: store, defaults: defaults)
        try await lock.setPIN("9999")
        try await lock.setEnabled(true)
        XCTAssertTrue(try await lock.unlock(reason: "test", pin: "9999"))
        XCTAssertFalse(try await lock.unlock(reason: "test", pin: "1111"))
    }
}
