//
//  CategoriesView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct CategoriesView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var categories: [CategoryDTO] = []
    @State private var newTitle = ""

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Categories")
                .font(.title)
                .padding(theme.contentPadding)

            HStack {
                TextField("New category", text: $newTitle)
                Button("Add") {
                    guard !newTitle.isEmpty else { return }
                    categories.append(CategoryDTO(title: newTitle, order: categories.count))
                    newTitle = ""
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(categories, id: \.id) { category in
                        VStack(spacing: 0) {
                            HStack {
                                Text(category.title)
                                Spacer(minLength: 0)
                                Button("Delete") {
                                    categories.removeAll { $0.id == category.id }
                                }
                            }
                            .padding(.horizontal, theme.contentPadding)
                            .padding(.vertical, 10)
                            Divider()
                        }
                    }
                }
            }
        }
        .task {
            categories = (try? await services.library.categories()) ?? []
        }
    }
}
