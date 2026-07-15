//
//  LiveSourceService.swift
//  AidokuServices
//
//  Facade over AidokuSources.SourceService.
//

import AidokuDomain
import AidokuSources
import Foundation

/// Production `SourceServing` wrapping the real `SourceService` actor.
public actor LiveSourceService: SourceServing {
    private let sourceService: AidokuSources.SourceService
    private let eventBus: AppEventBus

    public init(sourceService: AidokuSources.SourceService, eventBus: AppEventBus) {
        self.sourceService = sourceService
        self.eventBus = eventBus
    }

    public func installedSources() async throws -> [SourceDescriptor] {
        let installed = await sourceService.installedSources()
        return installed.map { Self.mapDescriptor($0.descriptor) }
    }

    public func source(id: SourceID) async throws -> SourceDescriptor? {
        guard let installed = await sourceService.source(for: id.rawValue) else { return nil }
        return Self.mapDescriptor(installed.descriptor)
    }

    public func install(sourceURL: URL) async throws -> SourceDescriptor {
        do {
            let installed = try await sourceService.importSource(from: sourceURL)
            await eventBus.publish(.sourcesChanged)
            return Self.mapDescriptor(installed.descriptor)
        } catch {
            throw AidokuError.source(String(describing: error))
        }
    }

    public func uninstall(id: SourceID) async throws {
        await sourceService.remove(source: id.rawValue)
        await eventBus.publish(.sourcesChanged)
    }

    public func mangaDetails(id: MangaID) async throws -> MangaDTO {
        guard let installed = await sourceService.source(for: id.sourceKey) else {
            throw AidokuError.notFound
        }
        do {
            let entry = MangaEntry(
                sourceKey: id.sourceKey,
                key: id.mangaKey,
                title: ""
            )
            let updated = try await installed.runner.getMangaUpdate(
                manga: entry,
                needsDetails: true,
                needsChapters: false
            )
            return updated.toMangaDTO()
        } catch {
            throw AidokuError.source(String(describing: error))
        }
    }

    public func chapters(for manga: MangaID) async throws -> [ChapterDTO] {
        guard let installed = await sourceService.source(for: manga.sourceKey) else {
            throw AidokuError.notFound
        }
        do {
            let entry = MangaEntry(
                sourceKey: manga.sourceKey,
                key: manga.mangaKey,
                title: ""
            )
            let updated = try await installed.runner.getMangaUpdate(
                manga: entry,
                needsDetails: false,
                needsChapters: true
            )
            let chapters = updated.chapters ?? []
            return chapters.enumerated().map { index, chapter in
                chapter.asDomainChapterDTO(mangaID: manga, sourceOrder: index)
            }
        } catch {
            throw AidokuError.source(String(describing: error))
        }
    }

    public func search(query: String, sourceID: SourceID?) async throws -> [MangaDTO] {
        let sources: [InstalledSource]
        if let sourceID {
            guard let one = await sourceService.source(for: sourceID.rawValue) else {
                return []
            }
            sources = [one]
        } else {
            sources = await sourceService.installedSources()
        }

        var results: [MangaDTO] = []
        for source in sources {
            do {
                let page = try await source.runner.getSearchMangaList(
                    query: query.isEmpty ? nil : query,
                    page: 1,
                    filters: []
                )
                results.append(contentsOf: page.entries.map { $0.toMangaDTO() })
            } catch {
                // Best-effort across sources; skip failures.
                continue
            }
        }
        return results
    }

    // MARK: - Mapping

    private static func mapDescriptor(_ source: AidokuSources.SourceDescriptor) -> SourceDescriptor {
        SourceDescriptor(
            id: SourceID(source.id),
            name: source.name,
            version: source.version,
            languages: source.languages,
            iconURL: source.imageURL ?? source.url,
            contentRating: mapContentRating(source.contentRating)
        )
    }

    private static func mapContentRating(_ rating: AidokuDomain.SourceContentRating) -> ContentRating {
        switch rating {
        case .safe: .safe
        case .containsNsfw: .suggestive
        case .primarilyNsfw: .nsfw
        }
    }
}

// Local extension if Bridge didn't add asDomainChapterDTO.
private extension ChapterEntry {
    func asDomainChapterDTO(mangaID: MangaID, sourceOrder: Int) -> ChapterDTO {
        ChapterDTO(
            id: ChapterID(
                sourceKey: mangaID.sourceKey,
                mangaKey: mangaID.mangaKey,
                chapterKey: key
            ),
            title: title,
            chapterNumber: chapterNumber,
            volumeNumber: volumeNumber,
            language: language ?? "en",
            scanlators: scanlators ?? [],
            dateUploaded: dateUploaded,
            sourceOrder: sourceOrder,
            locked: locked,
            thumbnailURL: thumbnail,
            url: url?.absoluteString
        )
    }
}
