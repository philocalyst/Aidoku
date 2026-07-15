//
//  InstallPathParsingTests.swift
//  AidokuSourcesTests
//

import Foundation
import Testing
@testable import AidokuSources

@Suite struct InstallPathParsingTests {
    @Test("Strips .aix extension")
    func stripsAix() {
        #expect(SourceFileStore.parseInstallPath("my.source.aix") == "my.source")
        #expect(SourceFileStore.parseInstallPath("/tmp/foo/en.mangadex.aix") == "en.mangadex")
    }

    @Test("Strips .zip extension")
    func stripsZip() {
        #expect(SourceFileStore.parseInstallPath("pack.zip") == "pack")
    }

    @Test("Handles URL last path component")
    func handlesURL() {
        let path = SourceFileStore.parseInstallPath("https://example.com/sources/en.foo.aix")
        #expect(path == "en.foo")
    }

    @Test("Valid source keys")
    func validKeys() {
        #expect(SourceFileStore.isValidSourceKey("en.mangadex"))
        #expect(SourceFileStore.isValidSourceKey("multi.foo-bar"))
        #expect(SourceFileStore.isValidSourceKey("a.b.c"))
    }

    @Test("Rejects empty and illegal characters")
    func invalidChars() {
        #expect(!SourceFileStore.isValidSourceKey(""))
        #expect(!SourceFileStore.isValidSourceKey("has space"))
        #expect(!SourceFileStore.isValidSourceKey("foo/bar"))
        #expect(!SourceFileStore.isValidSourceKey("foo_bar"))
    }

    @Test("Rejects reserved builtin prefixes")
    func reservedPrefixes() {
        #expect(!SourceFileStore.isValidSourceKey("local"))
        #expect(!SourceFileStore.isValidSourceKey("locally")) // hasPrefix("local")
        #expect(!SourceFileStore.isValidSourceKey("komga"))
        #expect(!SourceFileStore.isValidSourceKey("komga.myserver"))
        #expect(!SourceFileStore.isValidSourceKey("komgax")) // hasPrefix("komga")
        #expect(!SourceFileStore.isValidSourceKey("kavita.home"))
        #expect(!SourceFileStore.isValidSourceKey("suwayomi.box"))
        #expect(SourceFileStore.isValidSourceKey("en.mangadex"))
        #expect(SourceFileStore.isValidSourceKey("multi.foo"))
    }

    @Test("Directory for source id")
    func directoryForId() async {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuSources-test-\(UUID().uuidString)", isDirectory: true)
        let store = SourceFileStore(rootDirectory: root)
        let dir = await store.directory(forSourceId: "en.example")
        #expect(dir.lastPathComponent == "en.example")
        #expect(dir.deletingLastPathComponent().lastPathComponent == root.lastPathComponent)
        try? FileManager.default.removeItem(at: root)
    }
}
