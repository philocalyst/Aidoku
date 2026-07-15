//
//  ReaderHostViewController.swift
//  AidokuReaderApple
//
//  Top-level host that switches paged / webtoon / text children, owns
//  toolbar chrome, and bridges to ReaderSession + ReaderViewModel.
//

#if canImport(UIKit) && !os(watchOS)
import AidokuDomain
import AidokuReaderKit
import UIKit

@MainActor
public final class ReaderHostViewController: UIViewController {
    public let session: ReaderSession
    public private(set) var viewModel: ReaderViewModel
    public var pageLoader: (any PageLoader)? {
        didSet {
            pagedReader.pageLoader = pageLoader
            webtoonReader.pageLoader = pageLoader
            textReader.pageLoader = pageLoader
        }
    }

    public var onProgress: ((ReaderProgressReport) -> Void)?
    public var onClose: (() -> Void)?

    private let pagedReader: PagedReaderViewController
    private let webtoonReader: WebtoonReaderViewController
    private let textReader: TextReaderViewController
    private let toolbar = ReaderToolbarChromeView()
    private let activity = UIActivityIndicatorView(style: .large)

    private var eventTask: Task<Void, Never>?
    private weak var activeChild: UIViewController?

    public init(session: ReaderSession, configuration: ReaderConfiguration = .default) {
        self.session = session
        self.viewModel = ReaderViewModel(configuration: configuration)
        self.pagedReader = PagedReaderViewController(configuration: configuration)
        self.webtoonReader = WebtoonReaderViewController(configuration: configuration)
        self.textReader = TextReaderViewController(configuration: configuration)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        pagedReader.delegate = self
        webtoonReader.delegate = self
        textReader.delegate = self

        toolbar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(toolbar)
        NSLayoutConstraint.activate([
            toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            toolbar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])
        toolbar.onSliderEnded = { [weak self] value in
            guard let self else { return }
            let page = self.viewModel.page(forSliderValue: value)
            Task { await self.session.setCurrentPage(page) }
            self.routeSliderStop(value: CGFloat(value))
        }

        activity.translatesAutoresizingMaskIntoConstraints = false
        activity.hidesWhenStopped = true
        view.addSubview(activity)
        NSLayoutConstraint.activate([
            activity.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activity.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        view.addGestureRecognizer(tap)

        installReader(for: viewModel.state.readerKind)
        startEventLoop()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        Task {
            await session.saveProgress()
            let report = await session.progressReport()
            onProgress?(report)
        }
    }

    deinit {
        eventTask?.cancel()
    }

    // MARK: - Event loop

    private func startEventLoop() {
        eventTask?.cancel()
        eventTask = Task { [weak self] in
            guard let self else { return }
            let stream = await session.events()
            for await event in stream {
                await MainActor.run {
                    self.viewModel.apply(event)
                    self.render(event)
                }
            }
        }
    }

    private func render(_ event: ReaderEvent) {
        let state = viewModel.state
        toolbar.apply(state.toolbar)

        if state.isLoading {
            activity.startAnimating()
        } else {
            activity.stopAnimating()
        }

        switch event {
        case .pagesLoaded(_, let pages):
            installReader(for: state.readerKind)
            switch state.readerKind {
            case .paged, .textPaged:
                if state.isTextContent {
                    textReader.setPages(pages, startPage: state.currentPage)
                } else {
                    pagedReader.setPages(pages, startPage: state.currentPage)
                }
            case .webtoon:
                if let chapter = state.chapter {
                    webtoonReader.setPages(pages, chapter: chapter, startPage: state.currentPage)
                }
            case .textScroll:
                textReader.setPages(pages, startPage: state.currentPage)
            }

        case .configurationChanged(let configuration):
            pagedReader.apply(configuration: configuration)
            webtoonReader.apply(configuration: configuration)
            textReader.apply(configuration: configuration)
            installReader(for: viewModel.state.readerKind)

        case .pageChanged(let page, _, _):
            // Keep children in sync only when driven by session (not local scroll).
            _ = page

        case .barsVisibilityChanged:
            toolbar.apply(state.toolbar)

        default:
            break
        }
    }

    private func installReader(for kind: ReaderKind) {
        let child: UIViewController = {
            switch kind {
            case .paged:
                return viewModel.state.isTextContent ? textReader : pagedReader
            case .webtoon:
                return webtoonReader
            case .textPaged, .textScroll:
                return textReader
            }
        }()

        guard child !== activeChild else { return }
        activeChild?.willMove(toParent: nil)
        activeChild?.view.removeFromSuperview()
        activeChild?.removeFromParent()

        addChild(child)
        child.view.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(child.view, at: 0)
        NSLayoutConstraint.activate([
            child.view.topAnchor.constraint(equalTo: view.topAnchor),
            child.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            child.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            child.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        child.didMove(toParent: self)
        activeChild = child
    }

    private func routeSliderStop(value: CGFloat) {
        switch viewModel.state.readerKind {
        case .paged: pagedReader.sliderStopped(value: value)
        case .webtoon: webtoonReader.sliderStopped(value: value)
        case .textPaged, .textScroll: textReader.sliderStopped(value: value)
        }
    }

    // MARK: - Tap zones

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: view)
        let action = viewModel.handleTap(
            absolutePoint: ReaderPoint(x: Double(point.x), y: Double(point.y)),
            viewport: ReaderSize(width: Double(view.bounds.width), height: Double(view.bounds.height))
        )
        Task {
            switch action {
            case .previousPage, .nextPage, .previousChapter, .nextChapter:
                if action == .previousPage || action == .previousChapter {
                    await session.moveLeft()
                    routeMoveLeft()
                } else {
                    await session.moveRight()
                    routeMoveRight()
                }
            case .toggleBars:
                await session.toggleBars()
            case .goToPage(let page):
                await session.setCurrentPage(page)
            }
        }
    }

    private func routeMoveLeft() {
        switch viewModel.state.readerKind {
        case .paged: pagedReader.moveLeft()
        case .webtoon: webtoonReader.moveLeft()
        case .textPaged, .textScroll: textReader.moveLeft()
        }
    }

    private func routeMoveRight() {
        switch viewModel.state.readerKind {
        case .paged: pagedReader.moveRight()
        case .webtoon: webtoonReader.moveRight()
        case .textPaged, .textScroll: textReader.moveRight()
        }
    }
}

// MARK: - Child delegates

extension ReaderHostViewController: PagedReaderDelegate {
    public func pagedReader(_ reader: PagedReaderViewController, didChangePage page: Int) {
        Task { await session.setCurrentPage(page) }
    }

    public func pagedReaderRequestNextChapter(_ reader: PagedReaderViewController) {
        Task { await session.openNextChapter() }
    }

    public func pagedReaderRequestPreviousChapter(_ reader: PagedReaderViewController) {
        Task { await session.openPreviousChapter() }
    }

    public func pagedReaderToggleBars(_ reader: PagedReaderViewController) {
        Task { await session.toggleBars() }
    }
}

extension ReaderHostViewController: WebtoonReaderDelegate {
    public func webtoonReader(_ reader: WebtoonReaderViewController, didChangePage page: Int, position: Double?) {
        Task { await session.setCurrentPage(page, position: position) }
    }

    public func webtoonReaderRequestNextChapter(_ reader: WebtoonReaderViewController) {
        Task { await session.openNextChapter() }
    }

    public func webtoonReaderRequestPreviousChapter(_ reader: WebtoonReaderViewController) {
        Task { await session.openPreviousChapter() }
    }

    public func webtoonReaderToggleBars(_ reader: WebtoonReaderViewController) {
        Task { await session.toggleBars() }
    }
}

extension ReaderHostViewController: TextReaderDelegate {
    public func textReader(_ reader: TextReaderViewController, didChangePage page: Int, position: Double?) {
        Task { await session.setCurrentPage(page, position: position) }
    }

    public func textReaderRequestNextChapter(_ reader: TextReaderViewController) {
        Task { await session.openNextChapter() }
    }

    public func textReaderRequestPreviousChapter(_ reader: TextReaderViewController) {
        Task { await session.openPreviousChapter() }
    }

    public func textReaderToggleBars(_ reader: TextReaderViewController) {
        Task { await session.toggleBars() }
    }
}
#endif
