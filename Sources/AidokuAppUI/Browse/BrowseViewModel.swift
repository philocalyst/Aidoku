//
//  BrowseViewModel.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

// Search filtering uses Foundation string APIs.

@MainActor
public final class BrowseViewModel: ObservableObject {
    @Published public var installed: [SourceSummary] = []
    @Published public var external: [ExternalSourceSummary] = []
    @Published public var searchText: String = ""
    @Published public var isLoading = false
    @Published public var errorMessage: String?

    private let service: any SourceServing

    public init(service: any SourceServing) {
        self.service = service
    }

    public var pinned: [SourceSummary] {
        installed.filter(\.isPinned)
    }

    public var unpinned: [SourceSummary] {
        installed.filter { !$0.isPinned }
    }

    public var filteredInstalled: [SourceSummary] {
        filter(installed)
    }

    public func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            installed = try await service.installedSources()
            external = try await service.externalSources(query: nil)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func refreshExternal() async {
        do {
            external = try await service.externalSources(query: searchText.isEmpty ? nil : searchText)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func pin(_ source: SourceSummary) async {
        do {
            try await service.pin(sourceKey: source.key, pinned: !source.isPinned)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func uninstall(_ source: SourceSummary) async {
        do {
            try await service.uninstall(sourceKey: source.key)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func filter(_ sources: [SourceSummary]) -> [SourceSummary] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return sources }
        return sources.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.key.localizedCaseInsensitiveContains(q)
        }
    }
}
