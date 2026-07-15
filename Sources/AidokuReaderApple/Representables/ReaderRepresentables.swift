//
//  ReaderRepresentables.swift
//  AidokuReaderApple
//
//  SwiftCrossUI escape-hatch wrappers for UIKit / AppKit reader backends.
//

import AidokuDomain
import AidokuReaderKit
import Foundation
import SwiftCrossUI

// MARK: - Shared configuration bag passed into representables

/// Inputs shared by all platform representable wrappers.
public struct ReaderRepresentableState: Sendable {
    public var configuration: ReaderConfiguration
    public var pages: [ReaderPage]
    public var currentPage: Int
    public var chapter: ChapterDTO?

    public init(
        configuration: ReaderConfiguration = .default,
        pages: [ReaderPage] = [],
        currentPage: Int = 1,
        chapter: ChapterDTO? = nil
    ) {
        self.configuration = configuration
        self.pages = pages
        self.currentPage = currentPage
        self.chapter = chapter
    }
}

// MARK: - UIKit (iOS / tvOS via UIKitBackend)

#if canImport(UIKit) && !os(watchOS)

#if canImport(UIKitBackend)
import UIKitBackend
#endif
import UIKit

/// SCUI / SwiftUI-style wrapper around `PagedReaderViewController`.
public struct PagedReaderRepresentable {
    public var state: ReaderRepresentableState
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: (@MainActor (Int) -> Void)?

    public init(
        state: ReaderRepresentableState,
        pageLoader: (any PageLoader)? = nil,
        onPageChanged: (@MainActor (Int) -> Void)? = nil
    ) {
        self.state = state
        self.pageLoader = pageLoader
        self.onPageChanged = onPageChanged
    }
}

#if canImport(UIKitBackend)
extension PagedReaderRepresentable: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> PagedReaderViewController {
        let vc = PagedReaderViewController(configuration: state.configuration)
        vc.pageLoader = pageLoader
        vc.delegate = context.coordinator
        vc.setPages(state.pages, startPage: state.currentPage)
        return vc
    }

    public func updateUIViewController(_ controller: PagedReaderViewController, context: Context) {
        controller.pageLoader = pageLoader
        controller.delegate = context.coordinator
        context.coordinator.parent = self
        controller.apply(configuration: state.configuration)
        // Avoid full reload if pages identity unchanged — host can force via new array.
        controller.setPages(state.pages, startPage: state.currentPage)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    @MainActor
    public final class Coordinator: PagedReaderDelegate {
        var parent: PagedReaderRepresentable
        init(_ parent: PagedReaderRepresentable) { self.parent = parent }

        public func pagedReader(_ reader: PagedReaderViewController, didChangePage page: Int) {
            parent.onPageChanged?(page)
        }
        public func pagedReaderRequestNextChapter(_ reader: PagedReaderViewController) {}
        public func pagedReaderRequestPreviousChapter(_ reader: PagedReaderViewController) {}
        public func pagedReaderToggleBars(_ reader: PagedReaderViewController) {}
    }
}
#endif

/// SCUI wrapper around `WebtoonReaderViewController` (UICollectionView, no Texture).
public struct WebtoonReaderRepresentable {
    public var state: ReaderRepresentableState
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: (@MainActor (Int, Double?) -> Void)?

    public init(
        state: ReaderRepresentableState,
        pageLoader: (any PageLoader)? = nil,
        onPageChanged: (@MainActor (Int, Double?) -> Void)? = nil
    ) {
        self.state = state
        self.pageLoader = pageLoader
        self.onPageChanged = onPageChanged
    }
}

#if canImport(UIKitBackend)
extension WebtoonReaderRepresentable: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> WebtoonReaderViewController {
        let vc = WebtoonReaderViewController(configuration: state.configuration)
        vc.pageLoader = pageLoader
        vc.delegate = context.coordinator
        if let chapter = state.chapter {
            vc.setPages(state.pages, chapter: chapter, startPage: state.currentPage)
        } else {
            let placeholder = ChapterDTO(
                id: ChapterID(sourceKey: "local", mangaKey: "manga", chapterKey: "ch"),
                title: nil
            )
            vc.setPages(state.pages, chapter: placeholder, startPage: state.currentPage)
        }
        return vc
    }

    public func updateUIViewController(_ controller: WebtoonReaderViewController, context: Context) {
        controller.pageLoader = pageLoader
        controller.delegate = context.coordinator
        context.coordinator.parent = self
        controller.apply(configuration: state.configuration)
        if let chapter = state.chapter {
            controller.setPages(state.pages, chapter: chapter, startPage: state.currentPage)
        }
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    @MainActor
    public final class Coordinator: WebtoonReaderDelegate {
        var parent: WebtoonReaderRepresentable
        init(_ parent: WebtoonReaderRepresentable) { self.parent = parent }

        public func webtoonReader(_ reader: WebtoonReaderViewController, didChangePage page: Int, position: Double?) {
            parent.onPageChanged?(page, position)
        }
        public func webtoonReaderRequestNextChapter(_ reader: WebtoonReaderViewController) {}
        public func webtoonReaderRequestPreviousChapter(_ reader: WebtoonReaderViewController) {}
        public func webtoonReaderToggleBars(_ reader: WebtoonReaderViewController) {}
    }
}
#endif

/// SCUI wrapper around `TextReaderViewController`.
public struct TextReaderRepresentable {
    public var state: ReaderRepresentableState
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: (@MainActor (Int, Double?) -> Void)?

    public init(
        state: ReaderRepresentableState,
        pageLoader: (any PageLoader)? = nil,
        onPageChanged: (@MainActor (Int, Double?) -> Void)? = nil
    ) {
        self.state = state
        self.pageLoader = pageLoader
        self.onPageChanged = onPageChanged
    }
}

#if canImport(UIKitBackend)
extension TextReaderRepresentable: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> TextReaderViewController {
        let vc = TextReaderViewController(configuration: state.configuration)
        vc.pageLoader = pageLoader
        vc.delegate = context.coordinator
        vc.setPages(state.pages, startPage: state.currentPage)
        return vc
    }

    public func updateUIViewController(_ controller: TextReaderViewController, context: Context) {
        controller.pageLoader = pageLoader
        controller.delegate = context.coordinator
        context.coordinator.parent = self
        controller.apply(configuration: state.configuration)
        controller.setPages(state.pages, startPage: state.currentPage)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    @MainActor
    public final class Coordinator: TextReaderDelegate {
        var parent: TextReaderRepresentable
        init(_ parent: TextReaderRepresentable) { self.parent = parent }

        public func textReader(_ reader: TextReaderViewController, didChangePage page: Int, position: Double?) {
            parent.onPageChanged?(page, position)
        }
        public func textReaderRequestNextChapter(_ reader: TextReaderViewController) {}
        public func textReaderRequestPreviousChapter(_ reader: TextReaderViewController) {}
        public func textReaderToggleBars(_ reader: TextReaderViewController) {}
    }
}
#endif

/// Host shell as a representable (toolbar + child readers).
public struct ReaderHostRepresentable {
    public var session: ReaderSession
    public var configuration: ReaderConfiguration
    public var pageLoader: (any PageLoader)?

    public init(
        session: ReaderSession,
        configuration: ReaderConfiguration = .default,
        pageLoader: (any PageLoader)? = nil
    ) {
        self.session = session
        self.configuration = configuration
        self.pageLoader = pageLoader
    }
}

#if canImport(UIKitBackend)
extension ReaderHostRepresentable: UIViewControllerRepresentable {
    public func makeUIViewController(context: Context) -> ReaderHostViewController {
        let host = ReaderHostViewController(session: session, configuration: configuration)
        host.pageLoader = pageLoader
        return host
    }

    public func updateUIViewController(_ controller: ReaderHostViewController, context: Context) {
        controller.pageLoader = pageLoader
        Task {
            await session.updateConfiguration(configuration)
        }
    }
}
#endif

#endif // UIKit

// MARK: - AppKit

#if canImport(AppKit) && !targetEnvironment(macCatalyst)

#if canImport(AppKitBackend)
import AppKitBackend
#endif
import AppKit

public struct AppKitScrollReaderRepresentable {
    public var state: ReaderRepresentableState
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: (@MainActor (Int, Double?) -> Void)?

    public init(
        state: ReaderRepresentableState,
        pageLoader: (any PageLoader)? = nil,
        onPageChanged: (@MainActor (Int, Double?) -> Void)? = nil
    ) {
        self.state = state
        self.pageLoader = pageLoader
        self.onPageChanged = onPageChanged
    }
}

#if canImport(AppKitBackend)
extension AppKitScrollReaderRepresentable: NSViewRepresentable {
    public func makeNSView(context: Context) -> AppKitScrollReaderView {
        let view = AppKitScrollReaderView(configuration: state.configuration)
        view.pageLoader = pageLoader
        view.onPageChanged = { page, position in
            context.coordinator.parent.onPageChanged?(page, position)
        }
        view.setPages(state.pages, startPage: state.currentPage)
        return view
    }

    public func updateNSView(_ view: AppKitScrollReaderView, context: Context) {
        context.coordinator.parent = self
        view.pageLoader = pageLoader
        view.apply(configuration: state.configuration)
        view.setPages(state.pages, startPage: state.currentPage)
        view.onPageChanged = { page, position in
            context.coordinator.parent.onPageChanged?(page, position)
        }
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public final class Coordinator {
        var parent: AppKitScrollReaderRepresentable
        init(_ parent: AppKitScrollReaderRepresentable) { self.parent = parent }
    }
}
#endif

public struct AppKitPagedReaderRepresentable {
    public var state: ReaderRepresentableState
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: (@MainActor (Int) -> Void)?

    public init(
        state: ReaderRepresentableState,
        pageLoader: (any PageLoader)? = nil,
        onPageChanged: (@MainActor (Int) -> Void)? = nil
    ) {
        self.state = state
        self.pageLoader = pageLoader
        self.onPageChanged = onPageChanged
    }
}

#if canImport(AppKitBackend)
extension AppKitPagedReaderRepresentable: NSViewRepresentable {
    public func makeNSView(context: Context) -> AppKitPagedReaderView {
        let view = AppKitPagedReaderView(configuration: state.configuration)
        view.pageLoader = pageLoader
        view.onPageChanged = { page in
            context.coordinator.parent.onPageChanged?(page)
        }
        view.setPages(state.pages, startPage: state.currentPage)
        return view
    }

    public func updateNSView(_ view: AppKitPagedReaderView, context: Context) {
        context.coordinator.parent = self
        view.pageLoader = pageLoader
        view.apply(configuration: state.configuration)
        view.setPages(state.pages, startPage: state.currentPage)
        view.onPageChanged = { page in
            context.coordinator.parent.onPageChanged?(page)
        }
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public final class Coordinator {
        var parent: AppKitPagedReaderRepresentable
        init(_ parent: AppKitPagedReaderRepresentable) { self.parent = parent }
    }
}
#endif

#endif // AppKit
