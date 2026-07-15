//
//  PagedScrollPagingView.swift
//  AidokuReaderApple
//
//  Alternative to UIPageViewController: UIScrollView with isPagingEnabled.
//  Useful when fine-grained control over preload / double-page is needed.
//

#if canImport(UIKit) && !os(watchOS)
import AidokuReaderKit
import UIKit

@MainActor
public protocol PagedScrollPagingDelegate: AnyObject {
    func pagedScroll(_ view: PagedScrollPagingView, didSettleOnPage page: Int)
}

/// Horizontally (or vertically) paging scroll view that hosts one `ReaderPageImageView` per page.
@MainActor
public final class PagedScrollPagingView: UIView, UIScrollViewDelegate {
    public weak var delegate: PagedScrollPagingDelegate?

    public private(set) var configuration: ReaderConfiguration
    public private(set) var pages: [ReaderPage] = []
    public private(set) var currentPage: Int = 1
    public var pageLoader: (any PageLoader)?

    private let scrollView = UIScrollView()
    private var pageViews: [ReaderPageImageView] = []
    private var isProgrammatic = false

    public init(configuration: ReaderConfiguration = .default) {
        self.configuration = configuration
        super.init(frame: .zero)
        setup()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        scrollView.isPagingEnabled = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.bounces = true
        scrollView.delegate = self
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    public func apply(configuration: ReaderConfiguration) {
        self.configuration = configuration
        rebuild()
    }

    public func setPages(_ pages: [ReaderPage], startPage: Int = 1) {
        self.pages = pages.filter(\.isContentPage)
        rebuild()
        move(toPage: max(1, startPage), animated: false)
    }

    public func move(toPage page: Int, animated: Bool) {
        guard !pages.isEmpty else { return }
        let clamped = min(max(page, 1), pages.count)
        currentPage = clamped
        isProgrammatic = true

        let isVertical = configuration.readingMode == .vertical
        let isRTL = configuration.direction.isRTL

        let offset: CGPoint
        if isVertical {
            offset = CGPoint(x: 0, y: CGFloat(clamped - 1) * bounds.height)
        } else if isRTL {
            // Content is laid out LTR in the scroll view; RTL mode reverses index mapping.
            let visualIndex = pages.count - clamped
            offset = CGPoint(x: CGFloat(visualIndex) * bounds.width, y: 0)
        } else {
            offset = CGPoint(x: CGFloat(clamped - 1) * bounds.width, y: 0)
        }
        scrollView.setContentOffset(offset, animated: animated)
        if !animated {
            isProgrammatic = false
        }
        preloadAround(clamped)
        delegate?.pagedScroll(self, didSettleOnPage: clamped)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layoutPages()
        // Re-align after rotation / resize.
        move(toPage: currentPage, animated: false)
    }

    private func rebuild() {
        pageViews.forEach { $0.removeFromSuperview() }
        pageViews = pages.map { _ in
            let v = ReaderPageImageView()
            scrollView.addSubview(v)
            return v
        }
        for (idx, page) in pages.enumerated() {
            pageViews[idx].setPage(page, loader: pageLoader, configuration: configuration)
        }
        layoutPages()
    }

    private func layoutPages() {
        let size = bounds.size
        guard size.width > 0, size.height > 0 else { return }

        let isVertical = configuration.readingMode == .vertical
        let isRTL = configuration.direction.isRTL
        let count = pages.count

        if isVertical {
            scrollView.contentSize = CGSize(width: size.width, height: size.height * CGFloat(count))
            for (idx, view) in pageViews.enumerated() {
                view.frame = CGRect(
                    x: 0,
                    y: CGFloat(idx) * size.height,
                    width: size.width,
                    height: size.height
                )
            }
        } else {
            scrollView.contentSize = CGSize(width: size.width * CGFloat(count), height: size.height)
            for (idx, view) in pageViews.enumerated() {
                let visualIndex = isRTL ? (count - 1 - idx) : idx
                view.frame = CGRect(
                    x: CGFloat(visualIndex) * size.width,
                    y: 0,
                    width: size.width,
                    height: size.height
                )
            }
        }
    }

    private func preloadAround(_ page: Int) {
        let radius = configuration.pagesToPreload
        for offset in -radius...radius {
            let target = page + offset
            guard pages.indices.contains(target - 1) else { continue }
            pageViews[target - 1].setPage(
                pages[target - 1],
                loader: pageLoader,
                configuration: configuration
            )
        }
    }

    // MARK: - UIScrollViewDelegate

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        settle()
    }

    public func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        isProgrammatic = false
        settle()
    }

    private func settle() {
        guard bounds.width > 0, bounds.height > 0, !pages.isEmpty else { return }
        let isVertical = configuration.readingMode == .vertical
        let isRTL = configuration.direction.isRTL

        let page: Int
        if isVertical {
            page = Int(round(scrollView.contentOffset.y / bounds.height)) + 1
        } else {
            let visual = Int(round(scrollView.contentOffset.x / bounds.width))
            page = isRTL ? (pages.count - visual) : (visual + 1)
        }
        let clamped = min(max(page, 1), pages.count)
        if clamped != currentPage {
            currentPage = clamped
            preloadAround(clamped)
            delegate?.pagedScroll(self, didSettleOnPage: clamped)
        }
    }
}
#endif
