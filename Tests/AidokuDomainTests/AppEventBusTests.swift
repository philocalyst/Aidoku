//
//  AppEventBusTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class AppEventBusTests: XCTestCase {
    func testPublishDeliversToSubscriber() async {
        let bus = AppEventBus()
        let stream = await bus.subscribe()

        let expectation = expectation(description: "receive event")
        let task = Task {
            for await event in stream {
                if case .libraryChanged = event {
                    expectation.fulfill()
                    break
                }
            }
        }

        // Allow subscription to register
        try? await Task.sleep(for: .milliseconds(20))
        await bus.publish(.libraryChanged)

        await fulfillment(of: [expectation], timeout: 2)
        task.cancel()
    }
}
