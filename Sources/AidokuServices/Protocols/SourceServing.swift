//
//  SourceServing.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// Installed source catalog and lightweight content fetch facade.
public protocol SourceServing: Sendable {
    func installedSources() async throws -> [SourceDescriptor]
    func source(id: SourceID) async throws -> SourceDescriptor?
    func install(sourceURL: URL) async throws -> SourceDescriptor
    func uninstall(id: SourceID) async throws

    func mangaDetails(id: MangaID) async throws -> MangaDTO
    func chapters(for manga: MangaID) async throws -> [ChapterDTO]
    func search(query: String, sourceID: SourceID?) async throws -> [MangaDTO]

    /// Optional external catalog entries (source lists). Default empty.
    func externalCatalog(query: String?) async throws -> [SourceDescriptor]
    /// Optional home layout for a source. Default synthesizes a grid from search.
    func homeLayout(sourceID: SourceID) async throws -> [MangaDTO]
}

public extension SourceServing {
    func externalCatalog(query: String?) async throws -> [SourceDescriptor] {
        _ = query
        return []
    }

    func homeLayout(sourceID: SourceID) async throws -> [MangaDTO] {
        try await search(query: "", sourceID: sourceID)
    }
}
