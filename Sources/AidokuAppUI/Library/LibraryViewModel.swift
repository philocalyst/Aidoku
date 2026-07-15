//
//  LibraryViewModel.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation
import SwiftCrossUI

@MainActor
public final class LibraryViewModel: ObservableObject {
    @Published public var entries: [LibraryEntry] = []
    @Published public var categories: [CategoryDTO] = []
    @Published public var selectedCategory: String?
    @Published public var searchText: String = ""
    @Published public var isLoading = false
    @Published public var isRefreshing = false
    @Published public var errorMessage: String?
    @Published public var usesListLayout = false

    private let service: any LibraryServing
    private let settings: any SettingsServing

    public init(service: any LibraryServing, settings: any SettingsServing) {
        self.service = service
        self.settings = settings
    }

    public var filteredEntries: [LibraryEntry] {
        let base = entries
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return base }
        return base.filter {
            $0.manga.title.localizedCaseInsensitiveContains(query)
                || ($0.manga.author?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    public func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            categories = try await service.categories()
            entries = try await service.loadLibrary(category: selectedCategory)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            try await service.refreshLibrary()
            entries = try await service.loadLibrary(category: selectedCategory)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func selectCategory(_ title: String?) async {
        selectedCategory = title
        await load()
    }

    public func remove(_ id: MangaID) async {
        do {
            try await service.removeFromLibrary(id)
            entries.removeAll { $0.manga.id == id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public var showUnreadBadges: Bool {
        settings.bool(forKey: "Library.unreadChapterBadges")
    }
}
