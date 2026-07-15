//
//  WebtoonReaderViewController.swift
//  AidokuReaderApple
//
//  Vertical continuous reader using UICollectionView + custom layout.
//  Replaces the Texture/AsyncDisplayKit webtoon implementation.
//

#if canImport(UIKit) && !os(watchOS)
import AidokuDomain
import AidokuReaderKit
import UIKit

@MainActor
public protocol WebtoonReaderDelegate: AnyObject {
    func webtoonReader(_ reader: WebtoonReaderViewController, didChangePage page: Int, position: Double?)
    func webtoonReaderRequestNextChapter(_ reader: WebtoonReaderViewController)
    func webtoonReaderRequestPreviousChapter(_ reader: WebtoonReaderViewController)
    func webtoonReaderToggleBars(_ reader: WebtoonReaderViewController)
}

/// Multi-section model: each section is one chapter's pages.
public struct WebtoonChapterSection: Sendable, Hashable {
    public var chapter: ChapterDTO
    public var pages: [ReaderPage]

    public init(chapter: ChapterDTO, pages: [ReaderPage]) {
        self.chapter = chapter
        self.pages = pages
    }
}

@MainActor
public final class WebtoonReaderViewController: UIViewController {
    public weak var delegate: WebtoonReaderDelegate?

    public private(set) var configuration: ReaderConfiguration
    public var pageLoader: (any PageLoader)?

    public private(set) var sections: [WebtoonChapterSection] = []
    public private(set) var currentChapterIndex: Int = 0
    public private(set) var currentPage: Int = 1

    private let layout = VerticalContentOffsetPreservingLayout()
    private var collectionView: UICollectionView!
    private let zoomContainer = ZoomableScrollContainer()

    /// Cached aspect ratios keyed by page id.
    private var aspectRatios: [String: CGFloat] = [:]
    private var isSliding = false
    private var isZooming = false
    private let defaultRatio: CGFloat = 1.414

    public init(configuration: ReaderConfiguration = .default) {
        self.configuration = configuration
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = backgroundUIColor()

        layout.spacing = CGFloat(configuration.webtoonPageSpacing)
        layout.heightProvider = self

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.showsVerticalScrollIndicator = false
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.bounces = false
        collectionView.scrollsToTop = false
        collectionView.register(WebtoonPageCell.self, forCellWithReuseIdentifier: WebtoonPageCell.reuseIdentifier)
        collectionView.register(WebtoonTransitionCell.self, forCellWithReuseIdentifier: WebtoonTransitionCell.reuseIdentifier)

        // Embed collection view inside zoom container for pinch zoom.
        zoomContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(zoomContainer)
        NSLayoutConstraint.activate([
            zoomContainer.topAnchor.constraint(equalTo: view.topAnchor),
            zoomContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            zoomContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            zoomContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // For simplicity the collection view itself is the scroll surface;
        // zoom container handles double-tap / optional outer zoom.
        // Direct collection scroll is used for page progress.
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        zoomContainer.isHidden = true

        zoomContainer.doubleTapEnabled = !configuration.disableDoubleTap
        zoomContainer.maximumZoomScale = 5
        zoomContainer.onZoomScaleChanged = { [weak self] scale in
            self?.layout.setZoomScale(scale)
        }
    }

    // MARK: - Public API

    public func apply(configuration: ReaderConfiguration) {
        self.configuration = configuration
        layout.spacing = CGFloat(configuration.webtoonPageSpacing)
        zoomContainer.doubleTapEnabled = !configuration.disableDoubleTap
        view.backgroundColor = backgroundUIColor()
        collectionView.reloadData()
    }

    public func setSections(_ sections: [WebtoonChapterSection], chapterIndex: Int = 0, startPage: Int = 1) {
        self.sections = sections
        self.currentChapterIndex = min(max(chapterIndex, 0), max(sections.count - 1, 0))
        collectionView.reloadData()
        collectionView.layoutIfNeeded()
        scrollTo(page: max(1, startPage), animated: false)
    }

    public func setPages(_ pages: [ReaderPage], chapter: ChapterDTO, startPage: Int = 1) {
        setSections([WebtoonChapterSection(chapter: chapter, pages: pages)], chapterIndex: 0, startPage: startPage)
    }

    public func appendNextChapter(_ section: WebtoonChapterSection) {
        sections.append(section)
        collectionView.reloadData()
    }

    public func prependPreviousChapter(_ section: WebtoonChapterSection) {
        layout.isInsertingCellsAbove = true
        sections.insert(section, at: 0)
        currentChapterIndex += 1
        collectionView.reloadData()
    }

    public func scrollTo(page: Int, animated: Bool) {
        guard currentChapterIndex < sections.count else { return }
        let pages = sections[currentChapterIndex].pages
        let contentIndices = pages.enumerated().filter { $0.element.isContentPage }.map(\.offset)
        guard !contentIndices.isEmpty else { return }
        let idx = contentIndices[min(max(page - 1, 0), contentIndices.count - 1)]
        let indexPath = IndexPath(item: idx, section: currentChapterIndex)
        collectionView.scrollToItem(at: indexPath, at: .top, animated: animated)
        currentPage = page
        reportProgress()
    }

    public func moveLeft() {
        // Webtoon is vertical; left maps to previous page.
        scrollTo(page: currentPage - 1, animated: configuration.animatePageTransitions)
    }

    public func moveRight() {
        scrollTo(page: currentPage + 1, animated: configuration.animatePageTransitions)
    }

    public func sliderMoved(value: CGFloat) {
        isSliding = true
        let total = contentPageCount(in: currentChapterIndex)
        let page = ReaderToolbarModel.page(
            forSliderValue: Double(value),
            total: total,
            direction: .forward
        )
        scrollTo(page: page, animated: false)
    }

    public func sliderStopped(value: CGFloat) {
        isSliding = false
        sliderMoved(value: value)
    }

    // MARK: - Progress

    private func contentPageCount(in section: Int) -> Int {
        guard sections.indices.contains(section) else { return 0 }
        return sections[section].pages.filter(\.isContentPage).count
    }

    private func reportProgress() {
        let height = collectionView.contentSize.height
        let position: Double? = {
            guard height > 0 else { return nil }
            let y = collectionView.contentOffset.y
            return Double(min(max(y / height, 0), 1))
        }()
        delegate?.webtoonReader(self, didChangePage: currentPage, position: position)
    }

    private func updateCurrentPageFromScroll() {
        guard !isSliding, !isZooming else { return }
        let mid = CGPoint(
            x: collectionView.contentOffset.x + collectionView.bounds.width / 2,
            y: collectionView.contentOffset.y + collectionView.bounds.height / 2
        )
        guard let indexPath = collectionView.indexPathForItem(at: mid),
              sections.indices.contains(indexPath.section)
        else { return }

        if indexPath.section != currentChapterIndex {
            currentChapterIndex = indexPath.section
        }

        let pages = sections[indexPath.section].pages
        var contentIndex = 0
        for i in 0...indexPath.item {
            if pages[safe: i]?.isContentPage == true {
                contentIndex += 1
            }
        }
        if contentIndex > 0, contentIndex != currentPage {
            currentPage = contentIndex
            reportProgress()
        }

        // Infinite scroll: request next/previous near edges.
        if configuration.verticalInfiniteScroll {
            if indexPath.section == sections.count - 1,
               indexPath.item >= pages.count - 2 {
                delegate?.webtoonReaderRequestNextChapter(self)
            }
            if indexPath.section == 0, indexPath.item <= 1 {
                delegate?.webtoonReaderRequestPreviousChapter(self)
            }
        }
    }

    private func backgroundUIColor() -> UIColor {
        switch configuration.backgroundColor {
        case .black: return .black
        case .white: return .white
        case .system, .auto: return .systemBackground
        }
    }

    private var pillarboxScale: CGFloat {
        let size = ReaderSize(width: Double(view.bounds.width), height: Double(view.bounds.height))
        return configuration.pillarboxActive(viewport: size)
            ? CGFloat(configuration.pillarboxScale)
            : 1
    }
}

// MARK: - UICollectionViewDataSource

extension WebtoonReaderViewController: UICollectionViewDataSource {
    public func numberOfSections(in collectionView: UICollectionView) -> Int {
        sections.count
    }

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        sections[section].pages.count
    }

    public func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let page = sections[indexPath.section].pages[indexPath.item]
        if page.isTransition {
            let cell = collectionView.dequeueReusableCell(
                withReuseIdentifier: WebtoonTransitionCell.reuseIdentifier,
                for: indexPath
            ) as! WebtoonTransitionCell
            cell.configure(
                text: page.kind == .previousTransition ? "Previous chapter" : "Next chapter"
            )
            return cell
        }

        let cell = collectionView.dequeueReusableCell(
            withReuseIdentifier: WebtoonPageCell.reuseIdentifier,
            for: indexPath
        ) as! WebtoonPageCell
        cell.onAspectRatioResolved = { [weak self] ratio in
            guard let self else { return }
            self.aspectRatios[page.id] = ratio
            self.layout.invalidateLayout()
        }
        if let cached = aspectRatios[page.id] {
            cell.aspectRatio = cached
        }
        cell.configure(
            page: page,
            loader: pageLoader,
            configuration: configuration,
            pillarboxScale: pillarboxScale
        )
        return cell
    }
}

// MARK: - UICollectionViewDelegate

extension WebtoonReaderViewController: UICollectionViewDelegate {
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateCurrentPageFromScroll()
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        if configuration.hideBarsOnSwipe {
            delegate?.webtoonReaderToggleBars(self)
        }
    }
}

// MARK: - Height provider

extension WebtoonReaderViewController: WebtoonHeightProviding {
    public func webtoonHeight(for indexPath: IndexPath, width: CGFloat) -> CGFloat {
        guard sections.indices.contains(indexPath.section),
              sections[indexPath.section].pages.indices.contains(indexPath.item)
        else {
            return width * defaultRatio
        }
        let page = sections[indexPath.section].pages[indexPath.item]
        if page.isTransition {
            return view.bounds.height
        }
        let ratio = aspectRatios[page.id]
            ?? page.aspectRatio.map { CGFloat($0) }
            ?? defaultRatio
        let effectiveWidth = width * pillarboxScale
        return effectiveWidth * ratio
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
#endif
