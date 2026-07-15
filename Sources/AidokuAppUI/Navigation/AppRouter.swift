//
//  AppRouter.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation
import SwiftCrossUI

/// Owns tab selection and a shared navigation path for the SCUI shell.
@MainActor
public final class AppRouter: ObservableObject {
    @Published public var selectedTab: MainTab
    @Published public var path: NavigationPath

    public init(selectedTab: MainTab = .library, path: NavigationPath = NavigationPath()) {
        self.selectedTab = selectedTab
        self.path = path
    }

    public func select(_ tab: MainTab) {
        if selectedTab == tab {
            path.removeAll()
        } else {
            selectedTab = tab
            path.removeAll()
        }
    }

    public func push(_ route: Route) {
        path.append(route)
    }

    public func pop(_ count: Int = 1) {
        path.removeLast(count)
    }

    public func popToRoot() {
        path.removeAll()
    }

    public func openManga(_ id: MangaID) {
        push(.manga(id))
    }

    public func openReader(_ id: ChapterID) {
        push(.reader(id))
    }

    public func openSource(_ sourceKey: String) {
        push(.sourceHome(sourceKey: sourceKey))
    }
}
