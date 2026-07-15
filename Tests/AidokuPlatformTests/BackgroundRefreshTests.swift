//
//  BackgroundRefreshTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class BackgroundRefreshTests: XCTestCase {
    func testNullBackgroundRefreshScheduleAndRun() async throws {
        let service = NullBackgroundRefreshService()
        let expectation = expectation(description: "handler")
        await service.register(identifier: .libraryRefresh) {
            expectation.fulfill()
        }
        try await service.schedule(
            BackgroundRefreshRequest(identifier: .libraryRefresh, earliestBeginDate: Date().addingTimeInterval(3600))
        )
        let scheduled = await service.scheduled
        XCTAssertEqual(scheduled.count, 1)
        await service.runNow(identifier: .libraryRefresh)
        await fulfillment(of: [expectation], timeout: 1)
    }

    func testTimerBackgroundRefreshRunNow() async {
        let service = TimerBackgroundRefreshService(defaultInterval: 10_000)
        let counter = Counter()
        await service.register(identifier: .downloads) {
            await counter.increment()
        }
        await service.runNow(identifier: .downloads)
        let value = await counter.value
        XCTAssertEqual(value, 1)
    }

    func testTimerBackgroundRefreshCancel() async throws {
        let service = TimerBackgroundRefreshService(defaultInterval: 10_000)
        await service.register(identifier: .backup) {}
        try await service.schedule(
            BackgroundRefreshRequest(
                identifier: .backup,
                earliestBeginDate: Date().addingTimeInterval(5)
            )
        )
        await service.cancel(identifier: .backup)
        await service.cancelAll()
    }

    func testBackgroundTaskIdentifierCodable() throws {
        let id = BackgroundTaskIdentifier.libraryRefresh
        let data = try JSONEncoder().encode(id)
        let decoded = try JSONDecoder().decode(BackgroundTaskIdentifier.self, from: data)
        XCTAssertEqual(id, decoded)
    }
}

private actor Counter {
    private(set) var value = 0
    func increment() { value += 1 }
}
