//
//  RevealFileService.swift
//  AidokuPlatform
//
//  Reveal a file or folder in the system file manager.
//

import Foundation

/// Reveals files/folders in Finder, Explorer, or a desktop file manager.
public protocol RevealFileService: Sendable {
    @discardableResult
    func reveal(fileAt url: URL) async -> Bool

    @discardableResult
    func reveal(directoryAt url: URL) async -> Bool
}

public extension RevealFileService {
    func reveal(directoryAt url: URL) async -> Bool {
        await reveal(fileAt: url)
    }
}

public struct NullRevealFileService: RevealFileService {
    public init() {}

    public func reveal(fileAt url: URL) async -> Bool { false }
    public func reveal(directoryAt url: URL) async -> Bool { false }
}

#if canImport(AppKit)
import AppKit

@MainActor
public final class AppKitRevealFileService: RevealFileService, @unchecked Sendable {
    public init() {}

    public func reveal(fileAt url: URL) async -> Bool {
        NSWorkspace.shared.activateFileViewerSelecting([url])
        return true
    }

    public func reveal(directoryAt url: URL) async -> Bool {
        NSWorkspace.shared.open(url)
    }
}
#endif

#if canImport(UIKit) && !os(watchOS)
import UIKit

/// iOS has no system file reveal; optionally opens a share sheet if a presenter is set.
@MainActor
public final class UIKitRevealFileService: RevealFileService, @unchecked Sendable {
    public weak var presenter: UIViewController?

    public init(presenter: UIViewController? = nil) {
        self.presenter = presenter
    }

    public func reveal(fileAt url: URL) async -> Bool {
        guard let presenter else { return false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
        }
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let pop = controller.popoverPresentationController {
            pop.sourceView = presenter.view
            pop.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        presenter.present(controller, animated: true)
        return true
    }

    public func reveal(directoryAt url: URL) async -> Bool {
        await reveal(fileAt: url)
    }
}
#endif

#if os(Linux) || os(Windows)
/// Desktop reveal via `xdg-open` (Linux) or Explorer (Windows).
public struct ProcessRevealFileService: RevealFileService {
    public init() {}

    public func reveal(fileAt url: URL) async -> Bool {
#if os(Linux)
        let parent = url.deletingLastPathComponent()
        return await run("/usr/bin/env", arguments: ["xdg-open", parent.path])
#elseif os(Windows)
        return await run("explorer.exe", arguments: ["/select,", url.path])
#endif
    }

    public func reveal(directoryAt url: URL) async -> Bool {
#if os(Linux)
        return await run("/usr/bin/env", arguments: ["xdg-open", url.path])
#elseif os(Windows)
        return await run("explorer.exe", arguments: [url.path])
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

public enum RevealFileServiceFactory {
    @MainActor
    public static func live() -> any RevealFileService {
#if canImport(AppKit)
        return AppKitRevealFileService()
#elseif canImport(UIKit) && !os(watchOS)
        return UIKitRevealFileService()
#elseif os(Linux) || os(Windows)
        return ProcessRevealFileService()
#else
        return NullRevealFileService()
#endif
    }

    public static func null() -> any RevealFileService {
        NullRevealFileService()
    }
}
