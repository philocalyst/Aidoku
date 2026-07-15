//
//  AppleBackgroundRefresh.swift
//  AidokuPlatform
//
//  Optional BGTaskScheduler integration with Timer fallback.
//

import Foundation

#if canImport(BackgroundTasks)
import BackgroundTasks
#endif

/// Apple background refresh using `BGTaskScheduler` when available, else timer.
public actor AppleBackgroundRefreshService: BackgroundRefreshService {
    private let timerFallback: TimerBackgroundRefreshService
    private var handlers: [String: @Sendable () async -> Void] = [:]
    private var usesBGTasks: Bool

    public init(defaultInterval: TimeInterval = 60 * 60) {
#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        self.usesBGTasks = true
#else
        // macOS 13+ has BGTaskScheduler in limited form; prefer timer for AppKit apps.
        self.usesBGTasks = false
#endif
        self.timerFallback = TimerBackgroundRefreshService(defaultInterval: defaultInterval)
    }

    /// Force timer-only mode (tests / macOS).
    public func setUsesBGTasks(_ value: Bool) {
#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        usesBGTasks = value
#else
        usesBGTasks = false
#endif
    }

    public func register(
        identifier: BackgroundTaskIdentifier,
        handler: @escaping @Sendable () async -> Void
    ) async {
        handlers[identifier.rawValue] = handler
        await timerFallback.register(identifier: identifier, handler: handler)

#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        if usesBGTasks {
            let id = identifier.rawValue
            BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: nil) { [weak self] task in
                guard let self else {
                    task.setTaskCompleted(success: false)
                    return
                }
                Task {
                    await self.invokeHandler(id: id)
                    task.setTaskCompleted(success: true)
                }
            }
        }
#endif
    }

    public func schedule(_ request: BackgroundRefreshRequest) async throws {
#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        if usesBGTasks {
            let bgRequest = BGAppRefreshTaskRequest(identifier: request.identifier.rawValue)
            bgRequest.earliestBeginDate = request.earliestBeginDate
            do {
                try BGTaskScheduler.shared.submit(bgRequest)
                return
            } catch {
                // Fall through to timer.
            }
        }
#endif
        try await timerFallback.schedule(request)
    }

    public func cancel(identifier: BackgroundTaskIdentifier) async {
#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        if usesBGTasks {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier.rawValue)
        }
#endif
        await timerFallback.cancel(identifier: identifier)
    }

    public func cancelAll() async {
#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        if usesBGTasks {
            BGTaskScheduler.shared.cancelAllTaskRequests()
        }
#endif
        await timerFallback.cancelAll()
    }

    public func runNow(identifier: BackgroundTaskIdentifier) async {
        await invokeHandler(id: identifier.rawValue)
    }

    fileprivate func invokeHandler(id: String) async {
        if let handler = handlers[id] {
            await handler()
        }
    }
}

public enum BackgroundRefreshServiceFactory {
    public static func live(defaultInterval: TimeInterval = 60 * 60) -> any BackgroundRefreshService {
#if canImport(BackgroundTasks) && (os(iOS) || os(tvOS) || os(visionOS))
        return AppleBackgroundRefreshService(defaultInterval: defaultInterval)
#else
        return TimerBackgroundRefreshService(defaultInterval: defaultInterval)
#endif
    }

    public static func null() -> any BackgroundRefreshService {
        NullBackgroundRefreshService()
    }
}
