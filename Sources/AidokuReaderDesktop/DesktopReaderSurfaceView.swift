//
//  DesktopReaderSurfaceView.swift
//  AidokuReaderDesktop
//
//  SwiftCrossUI desktop reader surface used by AppUI on Linux / Windows / as
//  a pure-SCUI fallback. Native Gtk / WinUI / AppKit representables remain
//  available via DesktopReaderController for hosts that embed them directly.
//

import AidokuDomain
import AidokuReaderKit
import Foundation
import SwiftCrossUI

/// SCUI chrome + page surface for desktop platforms.
public struct DesktopReaderSurfaceView: View {
    public var chapterID: ChapterID
    public var pages: [ReaderPage]
    public var configuration: ReaderConfiguration
    public var onPageChanged: ((Int) -> Void)?
    public var onToggleChrome: (() -> Void)?

    @State private var model: DesktopReaderModel
    @State private var currentPage: Int = 1
    @State private var barsHidden: Bool = false

    public init(
        chapterID: ChapterID,
        pages: [ReaderPage],
        configuration: ReaderConfiguration = .default,
        startPage: Int = 1,
        onPageChanged: ((Int) -> Void)? = nil,
        onToggleChrome: (() -> Void)? = nil
    ) {
        self.chapterID = chapterID
        self.pages = pages
        self.configuration = configuration
        self.onPageChanged = onPageChanged
        self.onToggleChrome = onToggleChrome
        var vm = ReaderViewModel(configuration: configuration)
        let chapter = ChapterDTO(id: chapterID, title: nil)
        vm.apply(.chapterChanged(chapter))
        vm.apply(.pagesLoaded(chapter: chapterID, pages: pages))
        vm.apply(
            .pageChanged(
                page: max(1, startPage),
                position: nil,
                totalPages: pages.filter(\.isContentPage).count
            )
        )
        var desktop = DesktopReaderModel(viewModel: vm)
        desktop.viewport = DesktopViewport(width: 800, height: 1200, contentHeight: 0, scrollOffsetY: 0)
        desktop.viewport.contentHeight = desktop.totalContentHeight
        self._model = State(wrappedValue: desktop)
        self._currentPage = State(wrappedValue: max(1, startPage))
    }

    public var body: some View {
        VStack(spacing: 0) {
            if configuration.isScrollMode || configuration.readerKind == .webtoon {
                scrollBody
            } else {
                pagedBody
            }

            if barsHidden == false {
                desktopChrome
            }
        }
    }

    // MARK: - Scroll / webtoon

    @ViewBuilder
    private var scrollBody: some View {
        ScrollView {
            VStack(spacing: Int(model.pageSpacing)) {
                ForEach(Array(model.contentPages.enumerated()), id: \.element.id) { index, page in
                    VStack(spacing: 4) {
                        pageRow(page, index: index + 1)
                        Button("Go to page \(index + 1)") {
                            handleSelectPage(index + 1)
                        }
                    }
                }
            }
            .padding(.horizontal, Int(horizontalInset))
        }
    }

    // MARK: - Paged

    @ViewBuilder
    private var pagedBody: some View {
        let content = model.contentPages
        VStack(spacing: 12) {
            ZStack {
                backgroundFill
                if content.indices.contains(currentPage - 1) {
                    pageRow(content[currentPage - 1], index: currentPage)
                } else {
                    Text("No pages")
                        .foregroundColor(.gray)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack {
                Button("◀") { movePrevious() }
                    .disabled(currentPage <= 1)
                Spacer(minLength: 8)
                Button(pageLabel) {
                    barsHidden = !barsHidden
                    onToggleChrome?()
                }
                Spacer(minLength: 8)
                Button("▶") { moveNext() }
                    .disabled(currentPage >= content.count && !content.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    // MARK: - Chrome

    @ViewBuilder
    private var desktopChrome: some View {
        VStack(spacing: 4) {
            Divider()
            HStack {
                Text(pageLabel)
                    .font(.system(size: 11))
                Spacer(minLength: 8)
                Text(configuration.readingMode.rawValue.uppercased())
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                Spacer(minLength: 8)
                Text(backendLabel)
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }

    // MARK: - Page row

    @ViewBuilder
    private func pageRow(_ page: ReaderPage, index: Int) -> some View {
        VStack(spacing: 6) {
            if let text = page.text {
                Text(text)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if let url = page.imageURL {
                VStack(spacing: 4) {
                    Text("Page \(index)")
                        .font(.system(size: 13, weight: .medium))
                    Text(url)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 120)
                .padding(12)
            } else if page.isTransition {
                Text(page.kind == .previousTransition ? "Previous chapter" : "Next chapter")
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                Text("Page \(index)")
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .background(Color(white: 0.5, opacity: 0.08))
        .cornerRadius(6)
    }

    // MARK: - Navigation

    private var pageLabel: String {
        let total = max(model.contentPages.count, 1)
        return "\(currentPage) / \(total)"
    }

    private var horizontalInset: Double {
        model.pillarboxScale < 1 ? 24 : 8
    }

    private var backgroundFill: Color {
        switch configuration.backgroundColor {
        case .black: return .black
        case .white: return .white
        case .system, .auto: return Color(white: 0.5, opacity: 0.05)
        }
    }

    private var backendLabel: String {
        switch DesktopReaderBackend.resolved {
        case .gtk: return "Gtk"
        case .winui: return "WinUI"
        case .appkit: return "AppKit"
        case .automatic: return "Auto"
        }
    }

    private func movePrevious() {
        let action = model.viewModel.navigationAction(forMovingLeft: true)
        applyNavigation(action)
    }

    private func moveNext() {
        let action = model.viewModel.navigationAction(forMovingLeft: false)
        applyNavigation(action)
    }

    private func handleSelectPage(_ page: Int) {
        currentPage = page
        var next = model
        next.viewModel.setLocalPage(page)
        model = next
        onPageChanged?(page)
    }

    private func applyNavigation(_ action: ReaderNavigationAction) {
        let total = max(model.contentPages.count, 1)
        switch action {
        case .previousPage:
            currentPage = max(1, currentPage - 1)
        case .nextPage:
            currentPage = min(total, currentPage + 1)
        case .previousChapter, .nextChapter:
            break
        case .toggleBars:
            barsHidden = !barsHidden
            onToggleChrome?()
            return
        case .goToPage(let page):
            currentPage = min(max(page, 1), total)
        }
        var next = model
        next.viewModel.setLocalPage(currentPage)
        model = next
        onPageChanged?(currentPage)
    }
}

// MARK: - Platform plan for AppUI / native hosts

/// Opaque handle describing which native desktop surface AppUI should prefer.
public struct DesktopReaderPlatformPlan: Sendable {
    public var backend: DesktopReaderBackend
    public var model: DesktopReaderModel
    public var gtk: GtkScrollReaderDescription
    public var winUI: WinUIScrollReaderDescription
    public var mac: MacDesktopScrollReaderDescription
    public var paged: DesktopPagedReaderDescription

    public init(model: DesktopReaderModel, backend: DesktopReaderBackend = .automatic) {
        let resolved = backend == .automatic ? DesktopReaderBackend.resolved : backend
        self.backend = resolved
        self.model = model
        self.gtk = GtkScrollReaderDescription(model: model)
        self.winUI = WinUIScrollReaderDescription(model: model)
        self.mac = MacDesktopScrollReaderDescription(model: model)
        self.paged = DesktopPagedReaderDescription(model: model)
    }

    public static func make(
        pages: [ReaderPage],
        configuration: ReaderConfiguration,
        chapterID: ChapterID,
        startPage: Int = 1
    ) -> DesktopReaderPlatformPlan {
        var vm = ReaderViewModel(configuration: configuration)
        let chapter = ChapterDTO(id: chapterID, title: nil)
        vm.apply(.chapterChanged(chapter))
        vm.apply(.pagesLoaded(chapter: chapterID, pages: pages))
        vm.apply(
            .pageChanged(
                page: max(1, startPage),
                position: nil,
                totalPages: pages.filter(\.isContentPage).count
            )
        )
        return DesktopReaderPlatformPlan(model: DesktopReaderModel(viewModel: vm))
    }
}
