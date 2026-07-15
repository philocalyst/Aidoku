//
//  LiveLibraryService.swift
//  AidokuServices
//
//  GRDB-backed library facade.
//

import AidokuDomain
import AidokuPersistence
import Foundation

/// Production `LibraryServing` implementation over `AppDatabase`.
public actor LiveLibraryService: LibraryServing {
    private let database: AppDatabase
    private let eventBus: AppEventBus

    public init(database: AppDatabase, eventBus: AppEventBus) {
        self.database = database
        self.eventBus = eventBus
    }

    public func entries() async throws -> [LibraryEntry] {
        do {
            return try database.library.getEntries()
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func entry(for id: MangaID) async throws -> LibraryEntry? {
        do {
            return try database.library.getEntries().first { $0.id == id }
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func add(manga: MangaDTO, categories: [String]) async throws {
        do {
            try database.library.addToLibrary(domain: manga)
            if !categories.isEmpty {
                for title in categories {
                    if try !database.category.has(title: title) {
                        _ = try database.category.create(title: title)
                    }
                }
                try database.category.setMangaCategories(
                    sourceId: manga.id.sourceKey,
                    mangaId: manga.id.mangaKey,
                    categories: categories
                )
            }
            await eventBus.publish(.libraryChanged)
            if !categories.isEmpty {
                await eventBus.publish(.categoriesChanged)
            }
        } catch let error as AidokuError {
            throw error
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func remove(id: MangaID) async throws {
        do {
            try database.library.remove(sourceId: id.sourceKey, mangaId: id.mangaKey)
            await eventBus.publish(.libraryChanged)
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func setCategories(id: MangaID, categories: [String]) async throws {
        do {
            guard try database.library.has(sourceId: id.sourceKey, mangaId: id.mangaKey) else {
                throw AidokuError.notFound
            }
            for title in categories {
                if try !database.category.has(title: title) {
                    _ = try database.category.create(title: title)
                }
            }
            try database.category.setMangaCategories(
                sourceId: id.sourceKey,
                mangaId: id.mangaKey,
                categories: categories
            )
            await eventBus.publish(.libraryChanged)
            await eventBus.publish(.categoriesChanged)
        } catch let error as AidokuError {
            throw error
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }

    public func categories() async throws -> [String] {
        do {
            return try database.category.getTitles()
        } catch {
            throw AidokuError.persistence(String(describing: error))
        }
    }
}
