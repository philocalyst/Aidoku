//
//  FilePickingTests.swift
//  AidokuPlatformTests
//

import AidokuPlatform
import XCTest

final class FilePickingTests: XCTestCase {
    func testNullFilePickerReturnsConfiguredFiles() async throws {
        let url = URL(fileURLWithPath: "/tmp/test.cbz")
        let picker = NullFilePicker(
            openResult: [PickedFile(url: url, requiresSecurityScope: false)]
        )
        let files = try await picker.openFiles(allowedTypes: .archives, allowsMultiple: true)
        XCTAssertEqual(files.count, 1)
        XCTAssertEqual(files[0].url, url)
    }

    func testNullFilePickerSingleSelectionTruncates() async throws {
        let picker = NullFilePicker(
            openResult: [
                PickedFile(url: URL(fileURLWithPath: "/a"), requiresSecurityScope: false),
                PickedFile(url: URL(fileURLWithPath: "/b"), requiresSecurityScope: false)
            ]
        )
        let files = try await picker.openFiles(
            options: FileOpenOptions(allowsMultipleSelection: false)
        )
        XCTAssertEqual(files.count, 1)
    }

    func testNullFilePickerSaveWritesData() async throws {
        let dest = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuPlatform-save-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: dest) }

        let picker = NullFilePicker(saveResult: dest)
        let data = Data(#"{"ok":true}"#.utf8)
        let url = try await picker.saveFile(
            options: FileSaveOptions(suggestedName: "backup.json", allowedTypes: .json),
            data: data
        )
        XCTAssertEqual(url, dest)
        XCTAssertEqual(try Data(contentsOf: dest), data)
    }

    func testSecurityScopedAccessWithoutRequirement() async throws {
        let file = PickedFile(url: URL(fileURLWithPath: "/tmp"), requiresSecurityScope: false)
        let value = try await SecurityScopedAccess.withAccess(to: file) { url in
            url.path
        }
        XCTAssertEqual(value, "/tmp")
    }

    func testFileTypeFilterPresets() {
        XCTAssertFalse(FileTypeFilter.archives.extensions.isEmpty)
        XCTAssertFalse(FileTypeFilter.images.utTypes.isEmpty)
        XCTAssertEqual(FileTypeFilter.json.extensions, ["json"])
    }
}
