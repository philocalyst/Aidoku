//
//  InMemorySourceService.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

public actor InMemorySourceService: SourceServing {
    private var sources: [SourceID: SourceDescriptor]
    private var external: [SourceDescriptor]
    private var manga: [MangaID: MangaDTO]
    private var chapters: [MangaID: [ChapterDTO]]
    private let eventBus: AppEventBus

    public init(
        sources: [SourceDescriptor] = [],
        external: [SourceDescriptor] = [],
        manga: [MangaDTO] = [],
        chapters: [MangaID: [ChapterDTO]] = [:],
        eventBus: AppEventBus
    ) {
        self.sources = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
        self.external = external
        self.manga = Dictionary(uniqueKeysWithValues: manga.map { ($0.id, $0) })
        self.chapters = chapters
        self.eventBus = eventBus
    }

    public func installedSources() async throws -> [SourceDescriptor] {
        sources.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func source(id: SourceID) async throws -> SourceDescriptor? {
        sources[id]
    }

    public func install(sourceURL: URL) async throws -> SourceDescriptor {
        // Placeholder until SourceService lands — treats URL last path component / host as source id.
        var key = sourceURL.deletingPathExtension().lastPathComponent
        if key.isEmpty || key == "/" {
            key = sourceURL.host ?? sourceURL.absoluteString
        }
        if let existing = external.first(where: { $0.id.rawValue == key || $0.name == key }) {
            sources[existing.id] = existing
            await eventBus.publish(.sourcesChanged)
            return existing
        }
        let descriptor = SourceDescriptor(id: SourceID(key), name: key)
        sources[descriptor.id] = descriptor
        await eventBus.publish(.sourcesChanged)
        return descriptor
    }

    public func uninstall(id: SourceID) async throws {
        sources[id] = nil
        await eventBus.publish(.sourcesChanged)
    }

    public func mangaDetails(id: MangaID) async throws -> MangaDTO {
        guard let dto = manga[id] else { throw AidokuError.notFound }
        return dto
    }

    public func chapters(for manga: MangaID) async throws -> [ChapterDTO] {
        chapters[manga] ?? []
    }

    public func search(query: String, sourceID: SourceID?) async throws -> [MangaDTO] {
        let needle = query.lowercased()
        return manga.values.filter { dto in
            if let sourceID, dto.id.sourceID != sourceID { return false }
            if needle.isEmpty { return true }
            return dto.title.lowercased().contains(needle)
                || (dto.author?.lowercased().contains(needle) ?? false)
                || dto.tags.contains(where: { $0.lowercased().contains(needle) })
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    public func externalCatalog(query: String?) async throws -> [SourceDescriptor] {
        guard let query, !query.isEmpty else { return external }
        return external.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.id.rawValue.localizedCaseInsensitiveContains(query)
        }
    }

    public func homeLayout(sourceID: SourceID) async throws -> [MangaDTO] {
        try await search(query: "", sourceID: sourceID)
    }

    // Seed helpers (preview / tests)

    public func seed(manga dto: MangaDTO, chapters chapterList: [ChapterDTO] = []) {
        manga[dto.id] = dto
        if !chapterList.isEmpty {
            chapters[dto.id] = chapterList
        }
    }

    public func seed(source: SourceDescriptor) {
        sources[source.id] = source
    }
}
