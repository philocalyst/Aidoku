//
//  NullFilePicker.swift
//  AidokuPlatform
//

import Foundation

/// File picker that never presents UI. Configurable canned responses for tests.
public actor NullFilePicker: FilePickingService {
    public var openResult: [PickedFile]
    public var saveResult: URL?
    public var shouldThrowCancel: Bool

    public init(
        openResult: [PickedFile] = [],
        saveResult: URL? = nil,
        shouldThrowCancel: Bool = false
    ) {
        self.openResult = openResult
        self.saveResult = saveResult
        self.shouldThrowCancel = shouldThrowCancel
    }

    public func openFiles(options: FileOpenOptions) async throws -> [PickedFile] {
        if shouldThrowCancel { throw PlatformError.cancelled }
        if options.allowsMultipleSelection {
            return openResult
        }
        return Array(openResult.prefix(1))
    }

    public func saveFile(options: FileSaveOptions, data: Data?) async throws -> URL? {
        if shouldThrowCancel { throw PlatformError.cancelled }
        if let data, let saveResult {
            try data.write(to: saveResult, options: .atomic)
        }
        return saveResult
    }

    public func setOpenResult(_ files: [PickedFile]) {
        openResult = files
    }

    public func setSaveResult(_ url: URL?) {
        saveResult = url
    }
}
