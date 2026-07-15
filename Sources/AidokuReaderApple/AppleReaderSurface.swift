//
//  AppleReaderSurface.swift
//  AidokuReaderApple
//
//  High-level Apple entry used by AppUI to select UIKit vs AppKit surfaces
//  without importing Texture / Android.
//

import AidokuDomain
import AidokuReaderKit
import Foundation
import SwiftCrossUI

/// Which Apple reader surface is preferred for the current compile target.
public enum AppleReaderBackend: String, Sendable, Hashable {
    case uikit
    case appkit
    case unavailable

    public static var resolved: AppleReaderBackend {
        #if os(iOS) || os(tvOS) || os(visionOS)
        return .uikit
        #elseif os(macOS)
        return .appkit
        #elseif targetEnvironment(macCatalyst)
        return .uikit
        #else
        return .unavailable
        #endif
    }
}

/// Inputs for constructing an Apple reader surface from AppUI.
public struct AppleReaderSurfaceRequest: Sendable {
    public var chapterID: ChapterID
    public var pages: [ReaderPage]
    public var configuration: ReaderConfiguration
    public var currentPage: Int
    public var chapter: ChapterDTO?

    public init(
        chapterID: ChapterID,
        pages: [ReaderPage],
        configuration: ReaderConfiguration = .default,
        currentPage: Int = 1,
        chapter: ChapterDTO? = nil
    ) {
        self.chapterID = chapterID
        self.pages = pages
        self.configuration = configuration
        self.currentPage = currentPage
        self.chapter = chapter ?? ChapterDTO(id: chapterID, title: nil)
    }

    public var representableState: ReaderRepresentableState {
        ReaderRepresentableState(
            configuration: configuration,
            pages: pages,
            currentPage: currentPage,
            chapter: chapter
        )
    }

    public var surfaceKind: ReaderSurfaceKind {
        var state = ReaderViewModelState(configuration: configuration)
        state.pages = pages
        state.isTextContent = pages.contains(where: \.isTextPage)
            && pages.allSatisfy { $0.isTextPage || $0.isTransition }
        return ReaderSurfaceKindResolver.resolve(state: state)
    }
}

/// Factory that builds the appropriate Apple representable for a request.
public enum AppleReaderSurfaceFactory {
    /// Best surface kind + backend pair for AppUI routing.
    public static func route(request: AppleReaderSurfaceRequest) -> (AppleReaderBackend, ReaderSurfaceKind) {
        (AppleReaderBackend.resolved, request.surfaceKind)
    }

#if canImport(UIKit) && !os(watchOS)
    public static func paged(request: AppleReaderSurfaceRequest) -> PagedReaderRepresentable {
        PagedReaderRepresentable(state: request.representableState)
    }

    public static func webtoon(request: AppleReaderSurfaceRequest) -> WebtoonReaderRepresentable {
        WebtoonReaderRepresentable(state: request.representableState)
    }

    public static func text(request: AppleReaderSurfaceRequest) -> TextReaderRepresentable {
        TextReaderRepresentable(state: request.representableState)
    }
#endif

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
    public static func appKitScroll(request: AppleReaderSurfaceRequest) -> AppKitScrollReaderRepresentable {
        AppKitScrollReaderRepresentable(state: request.representableState)
    }

    public static func appKitPaged(request: AppleReaderSurfaceRequest) -> AppKitPagedReaderRepresentable {
        AppKitPagedReaderRepresentable(state: request.representableState)
    }
#endif
}

/// Pure SCUI chrome wrapping Apple native surfaces when backends cannot be
/// embedded (e.g. DefaultBackend without UIKitBackend/AppKitBackend).
///
/// On device builds with UIKitBackend / AppKitBackend, hosts should prefer
/// the `*Representable` types from `ReaderRepresentables.swift`.
public struct AppleReaderFallbackView: View {
    public var request: AppleReaderSurfaceRequest
    public var onPageChanged: ((Int) -> Void)?

    @State private var index: Int
    @State private var viewModel: ReaderViewModel

    public init(request: AppleReaderSurfaceRequest, onPageChanged: ((Int) -> Void)? = nil) {
        self.request = request
        self.onPageChanged = onPageChanged
        var vm = ReaderViewModel(configuration: request.configuration)
        if let chapter = request.chapter {
            vm.apply(.chapterChanged(chapter))
        }
        vm.apply(.pagesLoaded(chapter: request.chapterID, pages: request.pages))
        vm.apply(
            .pageChanged(
                page: request.currentPage,
                position: nil,
                totalPages: request.pages.filter(\.isContentPage).count
            )
        )
        self._viewModel = State(wrappedValue: vm)
        self._index = State(wrappedValue: max(1, request.currentPage))
    }

    public var body: some View {
        let content = viewModel.state.contentPages
        VStack(spacing: 12) {
            Text("\(index) / \(max(content.count, 1))")
                .font(.system(size: 12))
                .foregroundColor(.gray)

            ZStack {
                appleBackground
                if content.indices.contains(index - 1) {
                    let page = content[index - 1]
                    if let text = page.text {
                        Text(text).padding()
                    } else if let url = page.imageURL {
                        VStack {
                            Text("Image page \(index)")
                            Text(url)
                                .font(.system(size: 10))
                                .foregroundColor(.gray)
                                .lineLimit(2)
                        }
                        .padding()
                    } else {
                        Text("Page \(index)")
                    }
                } else {
                    Text("No pages")
                        .foregroundColor(.gray)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Button("Previous") { move(-1) }
                    .disabled(index <= 1)
                Spacer(minLength: 8)
                Text(request.configuration.readingMode.rawValue.uppercased())
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                Spacer(minLength: 8)
                Button("Next") { move(1) }
                    .disabled(index >= content.count)
            }
        }
        .padding()
    }

    private var appleBackground: Color {
        switch request.configuration.backgroundColor {
        case .black: return .black
        case .white: return .white
        case .system, .auto: return Color(white: 0.5, opacity: 0.08)
        }
    }

    private func move(_ delta: Int) {
        let total = max(viewModel.state.contentPages.count, 1)
        index = min(max(index + delta, 1), total)
        // SCUI `@State` uses get/set (no `_modify`); reassign after mutating copy.
        var next = viewModel
        next.setLocalPage(index)
        viewModel = next
        onPageChanged?(index)
    }
}
