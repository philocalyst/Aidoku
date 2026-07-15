//
//  SourceListDecodeTests.swift
//  AidokuSourcesTests
//

import AidokuDomain
import Foundation
import Testing
@testable import AidokuSources

@Suite struct SourceListDecodeTests {
    @Test("Decode modern codable source list")
    func decodeModernList() throws {
        let json = """
        {
          "name": "Official",
          "feedbackURL": "https://example.com/feedback",
          "sources": [
            {
              "id": "en.mangadex",
              "name": "MangaDex",
              "version": 6,
              "iconURL": "icons/mangadex.png",
              "downloadURL": "sources/en.mangadex.aix",
              "languages": ["en", "ja"],
              "contentRating": 0,
              "altNames": ["MD"]
            }
          ]
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(CodableSourceList.self, from: json)
        #expect(decoded.name == "Official")
        #expect(decoded.feedbackURL == "https://example.com/feedback")
        #expect(decoded.sources.count == 1)
        #expect(decoded.sources[0].id == "en.mangadex")
        #expect(decoded.sources[0].name == "MangaDex")
        #expect(decoded.sources[0].version == 6)
        #expect(decoded.sources[0].languages == ["en", "ja"])
        #expect(decoded.sources[0].contentRating == .safe)
        #expect(decoded.sources[0].altNames == ["MD"])

        let url = URL(string: "https://cdn.example.com/list.json")!
        let list = decoded.into(url: url)
        #expect(list.name == "Official")
        #expect(list.url == url)
        #expect(list.sources[0].sourceURL == url)
        #expect(list.sources[0].fileURL?.absoluteString.contains("en.mangadex.aix") == true)
    }

    @Test("Decode legacy external source array")
    func decodeLegacyArray() throws {
        let json = """
        [
          {
            "id": "en.foo",
            "name": "Foo",
            "version": 1,
            "lang": "en",
            "nsfw": 1,
            "file": "en.foo.aix",
            "icon": "en.foo.png"
          }
        ]
        """.data(using: .utf8)!

        var sources = try JSONDecoder().decode([ExternalSourceInfo].self, from: json)
        #expect(sources.count == 1)
        #expect(sources[0].id == "en.foo")
        #expect(sources[0].lang == "en")
        #expect(sources[0].resolvedContentRating == .containsNsfw)

        let base = URL(string: "https://legacy.example.com/")!
        sources[0] = sources[0].with(sourceURL: base)
        #expect(sources[0].fileURL?.absoluteString == "https://legacy.example.com/sources/en.foo.aix")
    }

    @Test("SourceContentRating string values")
    func contentRatingStrings() {
        #expect(SourceContentRating.safe.stringValue == "safe")
        #expect(SourceContentRating(stringValue: "containsNsfw") == .containsNsfw)
        #expect(SourceContentRating(stringValue: "primarilyNsfw") == .primarilyNsfw)
        #expect(SourceContentRating(stringValue: "nope") == nil)
    }

    @Test("Service loads source list via mock network")
    func serviceLoadsList() async throws {
        let listJSON = """
        {
          "name": "Test List",
          "sources": [
            {
              "id": "en.test",
              "name": "Test",
              "version": 1,
              "languages": ["en"],
              "contentRating": 0
            }
          ]
        }
        """.data(using: .utf8)!

        let mock = MockNetworkClient()
        await mock.setFallback(NetworkResponse(data: listJSON, statusCode: 200))

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("src-svc-\(UUID().uuidString)", isDirectory: true)
        let settings = FileSettingsStore.inMemory()
        let store = SourceFileStore(rootDirectory: root)
        let service = SourceService(fileStore: store, settings: settings, network: mock)

        let url = URL(string: "https://example.com/list.json")!
        let ok = await service.addSourceList(url: url)
        #expect(ok)

        let snap = await service.snapshot()
        #expect(snap.sourceLists.count == 1)
        #expect(snap.sourceLists[0].name == "Test List")
        #expect(snap.sourceLists[0].sources[0].id == "en.test")
        #expect(snap.sourceListLanguages.contains("en"))

        try? FileManager.default.removeItem(at: root)
    }
}
