//
//  MainTab.swift
//  AidokuAppUI
//

public enum MainTab: String, CaseIterable, Sendable, Hashable, Identifiable, Codable {
    case library
    case browse
    case search
    case history
    case settings

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .library: "Library"
        case .browse: "Browse"
        case .search: "Search"
        case .history: "History"
        case .settings: "Settings"
        }
    }

    /// Textual stand-in for SF Symbols (SCUI has no system images).
    public var symbol: String {
        switch self {
        case .library: "■"
        case .browse: "◎"
        case .search: "⌕"
        case .history: "◷"
        case .settings: "⚙"
        }
    }

    public var route: Route {
        switch self {
        case .library: .library
        case .browse: .browse
        case .search: .search
        case .history: .history
        case .settings: .settings
        }
    }
}
