//
//  SourceHomeView.swift
//  AidokuAppUI
//

import SwiftCrossUI

@MainActor
public final class SourceHomeViewModel: ObservableObject {
    @Published public var components: [HomeComponentModel] = []
    @Published public var isLoading = false
    @Published public var errorMessage: String?
    @Published public var selectedFilters: Set<String> = []
    @Published public var showFilterSheet = false
    @Published public var filterState = FilterState()

    public let sourceKey: String
    private let service: any SourceServing

    public init(sourceKey: String, service: any SourceServing) {
        self.sourceKey = sourceKey
        self.service = service
    }

    public var filterDescriptors: [FilterDescriptor] {
        [
            FilterDescriptor(id: "status", name: "Status", kind: .select, options: ["Ongoing", "Completed", "Hiatus"]),
            FilterDescriptor(id: "genre", name: "Genre", kind: .multiSelect, options: ["Action", "Romance", "Comedy", "Drama"]),
            FilterDescriptor(id: "sort", name: "Sort", kind: .sort, options: ["Popular", "Latest", "Title"]),
            FilterDescriptor(id: "has-chapters", name: "Has chapters", kind: .check),
        ]
    }

    public func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            components = try await service.homeComponents(sourceKey: sourceKey)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

public struct SourceHomeView: View {
    public var sourceKey: String
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var model: SourceHomeViewModel
    @Environment(\.aidokuTheme) private var theme

    public init(sourceKey: String, services: AppServices, path: Binding<NavigationPath>) {
        self.sourceKey = sourceKey
        self.services = services
        self._path = path
        self._model = State(wrappedValue: SourceHomeViewModel(sourceKey: sourceKey, service: services.sources))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(sourceKey)
                    .font(.title2)
                    .foregroundColor(theme.accent)
                Spacer(minLength: 8)
                Button(model.filterState.activeCount > 0 ? "Filters (\(model.filterState.activeCount))" : "Filters") {
                    model.showFilterSheet = true
                }
            }
            .padding(theme.contentPadding)

            if model.isLoading && model.components.isEmpty {
                SourceHomeSkeletonView()
            } else if let errorMessage = model.errorMessage {
                ErrorView(message: errorMessage) { await model.load() }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: theme.sectionSpacing) {
                        ForEach(model.components, id: \.id) { component in
                            componentView(component)
                        }
                    }
                    .padding(.bottom, theme.contentPadding)
                }
            }
        }
        .task { await model.load() }
        .sheet(isPresented: $model.showFilterSheet) {
            FilterSheetView(
                filters: model.filterDescriptors,
                state: $model.filterState,
                onApply: { model.showFilterSheet = false },
                onReset: {}
            )
        }
    }

    @ViewBuilder
    private func componentView(_ component: HomeComponentModel) -> some View {
        switch component {
        case .bigScroller(let title, let entries):
            HomeBigScrollerView(title: title, entries: entries, path: $path)
        case .scroller(let title, let entries):
            HomeScrollerView(title: title, entries: entries, path: $path)
        case .imageScroller(let title, let entries):
            HomeImageScrollerView(title: title, entries: entries, path: $path)
        case .list(let title, let entries):
            HomeListView(title: title, entries: entries, path: $path)
        case .chapterList(let title, let entries):
            HomeChapterListView(title: title, entries: entries, path: $path)
        case .filters(let title, let filters):
            HomeFiltersView(
                title: title,
                filters: filters,
                selected: model.selectedFilters,
                onToggle: { tag in
                    var next = model.selectedFilters
                    if next.contains(tag) {
                        next.remove(tag)
                    } else {
                        next.insert(tag)
                    }
                    model.selectedFilters = next
                }
            )
        case .links(let title, let links):
            HomeLinksView(title: title, links: links)
        case .grid(let title, let entries):
            HomeGridView(title: title, entries: entries, path: $path)
        }
    }
}
