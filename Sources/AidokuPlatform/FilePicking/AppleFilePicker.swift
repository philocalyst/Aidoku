//
//  AppleFilePicker.swift
//  AidokuPlatform
//
//  NSOpenPanel / NSSavePanel on macOS; UIDocumentPicker on iOS.
//

import Foundation

#if os(macOS)
import AppKit
import UniformTypeIdentifiers

/// macOS file picker using `NSOpenPanel` / `NSSavePanel`.
@MainActor
public final class AppleFilePicker: FilePickingService, @unchecked Sendable {
    public init() {}

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = options.canChooseDirectories
        panel.allowsMultipleSelection = options.allowsMultipleSelection
        panel.canCreateDirectories = false
        if let prompt = options.prompt {
            panel.prompt = prompt
        }
        applyTypeFilter(options.allowedTypes, to: panel)

        let response = panel.runModal()
        guard response == .OK else {
            return []
        }
        return panel.urls.map { PickedFile(url: $0, requiresSecurityScope: true) }
    }

    public func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL? {
        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = options.suggestedName
        if let prompt = options.prompt {
            panel.prompt = prompt
        }
        applyTypeFilter(options.allowedTypes, to: panel)

        let response = panel.runModal()
        guard response == .OK, let url = panel.url else {
            return nil
        }
        if let data {
            try data.write(to: url, options: .atomic)
        }
        return url
    }

    private func applyTypeFilter(_ filter: FileTypeFilter, to panel: NSSavePanel) {
        var types: [UTType] = filter.utTypes.compactMap { UTType($0) }
        for ext in filter.extensions {
            if let t = UTType(filenameExtension: ext) {
                types.append(t)
            }
        }
        if !types.isEmpty {
            panel.allowedContentTypes = types
        }
    }
}

#elseif os(iOS) || os(visionOS)
import UIKit
import UniformTypeIdentifiers

/// iOS / visionOS file picker using `UIDocumentPickerViewController`.
///
/// Set ``presenter`` before calling open/save (typically the top-most view controller).
@MainActor
public final class AppleFilePicker: NSObject, FilePickingService, @unchecked Sendable {
    public weak var presenter: UIViewController?
    /// Retains the active picker delegate for the duration of a presentation.
    private var activeProxy: DocumentPickerProxy?

    public init(presenter: UIViewController? = nil) {
        self.presenter = presenter
    }

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
        guard let presenter else {
            throw PlatformError.unavailable("AppleFilePicker.presenter is not set")
        }

        let types = utTypes(from: options.allowedTypes)
        return try await withCheckedThrowingContinuation { continuation in
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
            picker.allowsMultipleSelection = options.allowsMultipleSelection
            let proxy = DocumentPickerProxy { [weak self] urls in
                self?.activeProxy = nil
                let files = urls.map { PickedFile(url: $0, requiresSecurityScope: true) }
                continuation.resume(returning: files)
            } onCancel: { [weak self] in
                self?.activeProxy = nil
                continuation.resume(returning: [])
            }
            self.activeProxy = proxy
            picker.delegate = proxy
            presenter.present(picker, animated: true)
        }
    }

    public func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL? {
        guard let presenter else {
            throw PlatformError.unavailable("AppleFilePicker.presenter is not set")
        }
        guard let data else {
            throw PlatformError.unavailable("UIDocumentPicker export requires data to write first")
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(options.suggestedName)
        try data.write(to: tempURL, options: .atomic)

        return try await withCheckedThrowingContinuation { continuation in
            let picker = UIDocumentPickerViewController(forExporting: [tempURL], asCopy: true)
            let proxy = DocumentPickerProxy { [weak self] urls in
                self?.activeProxy = nil
                continuation.resume(returning: urls.first)
            } onCancel: { [weak self] in
                self?.activeProxy = nil
                continuation.resume(returning: nil)
            }
            self.activeProxy = proxy
            picker.delegate = proxy
            presenter.present(picker, animated: true)
        }
    }

    private func utTypes(from filter: FileTypeFilter) -> [UTType] {
        var types: [UTType] = filter.utTypes.compactMap { UTType($0) }
        for ext in filter.extensions {
            if let t = UTType(filenameExtension: ext) {
                types.append(t)
            }
        }
        return types.isEmpty ? [.item] : types
    }
}

private final class DocumentPickerProxy: NSObject, UIDocumentPickerDelegate {
    let onPick: ([URL]) -> Void
    let onCancel: () -> Void
    private var finished = false

    init(onPick: @escaping ([URL]) -> Void, onCancel: @escaping () -> Void) {
        self.onPick = onPick
        self.onCancel = onCancel
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard !finished else { return }
        finished = true
        onPick(urls)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        guard !finished else { return }
        finished = true
        onCancel()
    }
}

#else

/// Stub Apple picker on non-Apple platforms.
public actor AppleFilePicker: FilePickingService {
    public init() {}

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
        throw PlatformError.unsupported("AppleFilePicker is only available on Apple platforms")
    }

    public func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL? {
        throw PlatformError.unsupported("AppleFilePicker is only available on Apple platforms")
    }
}

#endif
