//
//  OpenURLService.swift
//  AidokuPlatform
//

import Foundation

/// Opens URLs in the system browser / registered handlers.
public protocol OpenURLService: Sendable {
    @discardableResult
    func open(_ url: URL) async -> Bool
}

/// No-op open URL service.
public struct NullOpenURLService: OpenURLService {
    public init() {}

    public func open(_ url: URL) async -> Bool {
        false
    }
}

#if canImport(UIKit) && !os(watchOS)
import UIKit

@MainActor
public final class UIKitOpenURLService: OpenURLService, @unchecked Sendable {
    public init() {}

    public func open(_ url: URL) async -> Bool {
        await UIApplication.shared.open(url)
    }
}
#endif

#if canImport(AppKit)
import AppKit

@MainActor
public final class AppKitOpenURLService: OpenURLService, @unchecked Sendable {
    public init() {}

    public func open(_ url: URL) async -> Bool {
        NSWorkspace.shared.open(url)
    }
}
#endif

#if os(Linux) || os(Windows)
/// Process-based open for Linux (`xdg-open`) and Windows (`cmd /c start`).
public struct ProcessOpenURLService: OpenURLService {
    public init() {}

    public func open(_ url: URL) async -> Bool {
#if os(Linux)
        return await run("/usr/bin/env", arguments: ["xdg-open", url.absoluteString])
#elseif os(Windows)
        return await run("cmd.exe", arguments: ["/c", "start", "", url.absoluteString])
#endif
    }

    private func run(_ executable: String, arguments: [String]) async -> Bool {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            do {
                try process.run()
                process.terminationHandler = { proc in
                    continuation.resume(returning: proc.terminationStatus == 0)
                }
            } catch {
                continuation.resume(returning: false)
            }
        }
    }
}
#endif

/// Factory that picks a live open-URL implementation for the current OS.
public enum OpenURLServiceFactory {
    @MainActor
    public static func live() -> any OpenURLService {
#if canImport(UIKit) && !os(watchOS)
        return UIKitOpenURLService()
#elseif canImport(AppKit)
        return AppKitOpenURLService()
#elseif os(Linux) || os(Windows)
        return ProcessOpenURLService()
#else
        return NullOpenURLService()
#endif
    }

    public static func null() -> any OpenURLService {
        NullOpenURLService()
    }
}
