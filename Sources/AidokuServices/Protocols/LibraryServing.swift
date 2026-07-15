//
//  LibraryServing.swift
//  AidokuServices
//

import AidokuDomain
import Foundation

/// Library CRUD and category membership.
public protocol LibraryServing: Sendable {
    func entries() async throws -> [LibraryEntry]
    func entry(for id: MangaID) async throws -> LibraryEntry?
    func add(manga: MangaDTO, categories: [String]) async throws
    func remove(id: MangaID) async throws
    func setCategories(id: MangaID, categories: [String]) async throws
    func categories() async throws -> [String]
}
