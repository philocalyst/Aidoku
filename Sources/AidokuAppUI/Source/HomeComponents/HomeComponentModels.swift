//
//  HomeComponentModels.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation

public struct HomeLinkModel: Hashable, Codable, Sendable, Identifiable {
    public var id: String { title + (url ?? "") }
    public var title: String
    public var url: String?

    public init(title: String, url: String? = nil) {
        self.title = title
        self.url = url
    }
}

/// Platform-agnostic home layout building blocks (mirrors AidokuRunner HomeComponent cases).
public enum HomeComponentModel: Hashable, Codable, Sendable, Identifiable {
    case bigScroller(title: String?, entries: [MangaDTO])
    case scroller(title: String?, entries: [MangaDTO])
    case imageScroller(title: String?, entries: [MangaDTO])
    case list(title: String?, entries: [MangaDTO])
    case chapterList(title: String?, entries: [MangaDTO])
    case filters(title: String?, filters: [String])
    case links(title: String?, links: [HomeLinkModel])
    case grid(title: String?, entries: [MangaDTO])

    public var id: String {
        switch self {
        case .bigScroller(let title, _): "big-\(title ?? "")"
        case .scroller(let title, _): "scroll-\(title ?? "")"
        case .imageScroller(let title, _): "img-\(title ?? "")"
        case .list(let title, _): "list-\(title ?? "")"
        case .chapterList(let title, _): "chlist-\(title ?? "")"
        case .filters(let title, _): "filters-\(title ?? "")"
        case .links(let title, _): "links-\(title ?? "")"
        case .grid(let title, _): "grid-\(title ?? "")"
        }
    }

    public var title: String? {
        switch self {
        case .bigScroller(let title, _),
             .scroller(let title, _),
             .imageScroller(let title, _),
             .list(let title, _),
             .chapterList(let title, _),
             .filters(let title, _),
             .links(let title, _),
             .grid(let title, _):
            return title
        }
    }
}
