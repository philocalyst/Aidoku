//
//  InMemoryLibraryService.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

public actor InMemoryLibraryService: LibraryServing {
    private var store: [MangaID: LibraryEntry]
    private let eventBus: AppEventBus

    public init(entries: [LibraryEntry] = [], eventBus: AppEventBus) {
        self.store = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        self.eventBus = eventBus
    }

    public func entries() async throws -> [LibraryEntry] {
        store.values.sorted { $0.lastOpened > $1.lastOpened }
    }

    public func entry(for id: MangaID) async throws -> LibraryEntry? {
        store[id]
    }

    public func add(manga: MangaDTO, categories: [String]) async throws {
        store[manga.id] = LibraryEntry(manga: manga, categoryTitles: categories)
        await eventBus.publish(.libraryChanged)
        if !categories.isEmpty {
            await eventBus.publish(.categoriesChanged)
        }
    }

    public func remove(id: MangaID) async throws {
        store[id] = nil
        await eventBus.publish(.libraryChanged)
    }

    public func setCategories(id: MangaID, categories: [String]) async throws {
        guard var entry = store[id] else {
            throw AidokuError.notFound
        }
        entry.categoryTitles = categories
        store[id] = entry
        await eventBus.publish(.libraryChanged)
        await eventBus.publish(.categoriesChanged)
    }

    public func categories() async throws -> [String] {
        let set = Set(store.values.flatMap(\.categoryTitles))
        return set.sorted()
    }
}
