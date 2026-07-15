//
//  HistoryViewModel.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

public struct HistorySection: Hashable, Identifiable, Sendable {
    public var id: Int { daysAgo }
    public var daysAgo: Int
    public var title: String
    public var entries: [HistoryEntryDTO]

    public init(daysAgo: Int, title: String, entries: [HistoryEntryDTO]) {
        self.daysAgo = daysAgo
        self.title = title
        self.entries = entries
    }
}

@MainActor
public final class HistoryViewModel: ObservableObject {
    @Published public var sections: [HistorySection] = []
    @Published public var searchText = ""
    @Published public var isLoading = false
    @Published public var errorMessage: String?
    @Published public var locked = false

    private let service: any HistoryServing
    private let settings: any SettingsServing

    public init(service: any HistoryServing, settings: any SettingsServing) {
        self.service = service
        self.settings = settings
        self.locked = settings.bool(forKey: "History.lockHistoryTab")
    }

    public func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            locked = settings.bool(forKey: "History.lockHistoryTab")
            let entries = try await service.loadHistory(query: searchText.isEmpty ? nil : searchText)
            sections = Self.group(entries)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func delete(_ entry: HistoryEntryDTO) async {
        do {
            try await service.delete(entry)
            await load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func clear() async {
        do {
            try await service.clearHistory()
            sections = []
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func unlock() {
        locked = false
    }

    private static func group(_ entries: [HistoryEntryDTO]) -> [HistorySection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { entry -> Int in
            calendar.dateComponents([.day], from: calendar.startOfDay(for: entry.date), to: calendar.startOfDay(for: Date())).day ?? 0
        }
        return grouped.keys.sorted().map { days in
            let title: String
            switch days {
            case 0: title = "Today"
            case 1: title = "Yesterday"
            default: title = "\(days) days ago"
            }
            return HistorySection(
                daysAgo: days,
                title: title,
                entries: grouped[days] ?? []
            )
        }
    }
}
