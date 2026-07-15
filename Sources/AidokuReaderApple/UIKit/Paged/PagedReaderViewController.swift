//
//  PagedReaderViewController.swift
//  AidokuReaderApple
//
//  UIPageViewController-based paged reader with PageLoader integration.
//  Full single + double-page structure ported from ReaderPagedViewController
//  (no Texture).
//

#if canImport(UIKit) && !os(watchOS)
import AidokuDomain
import AidokuReaderKit
import UIKit

@MainActor
public protocol PagedReaderDelegate: AnyObject {
    func pagedReader(_ reader: PagedReaderViewController, didChangePage page: Int)
    func pagedReaderRequestNextChapter(_ reader: PagedReaderViewController)
    func pagedReaderRequestPreviousChapter(_ reader: PagedReaderViewController)
    func pagedReaderToggleBars(_ reader: PagedReaderViewController)
}

/// Paged (LTR / RTL / vertical) reader backed by `UIPageViewController`.
@MainActor
public final class PagedReaderViewController: UIViewController {
    public weak var delegate: PagedReaderDelegate?

    public private(set) var configuration: ReaderConfiguration
    public private(set) var pages: [ReaderPage] = []
    public private(set) var currentPage: Int = 1
    public var pageLoader: (any PageLoader)?

    private var pageViewController: UIPageViewController!
    /// Ordered visual slots (single page, spread, or transition).
    private var slotControllers: [UIViewController] = []
    private var slotModels: [DoublePageSlot] = []
    private var isProgrammaticMove = false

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
        rebuildPageViewController()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // Rebuild spreads when rotating between portrait/landscape auto mode.
        if usesDoublePages != (slotModels.contains { $0.isSpread }) {
            reloadPages(startPage: currentPage)
        }
    }

    // MARK: - Public API

    public func apply(configuration: ReaderConfiguration) {
        let orientationChanged =
            (self.configuration.readingMode == .vertical) != (configuration.readingMode == .vertical)
        self.configuration = configuration
        view.backgroundColor = backgroundUIColor()
        if orientationChanged {
            rebuildPageViewController()
        }
        reloadPages(startPage: currentPage)
    }

    public func setPages(_ pages: [ReaderPage], startPage: Int = 1) {
        self.pages = pages
        rebuildPageControllers()
        move(toPage: max(1, startPage), animated: false)
    }

    /// Whether double-page spreads should be used for the current viewport.
    public var usesDoublePages: Bool {
        let bounds = isViewLoaded ? view.bounds : .zero
        let size = ReaderSize(
            width: Double(bounds.width),
            height: Double(bounds.height)
        )
        return configuration.usesDoublePages(viewport: size)
    }

    /// Slot list for the current content page count (single or double-page).
    public var doublePageSlots: [DoublePageSlot] {
        let bounds = isViewLoaded ? view.bounds : CGRect(x: 0, y: 0, width: 800, height: 1200)
        return DoublePageLayout.slots(
            totalPages: contentCount,
            configuration: configuration,
            viewport: ReaderSize(
                width: Double(bounds.width > 0 ? bounds.width : 800),
                height: Double(bounds.height > 0 ? bounds.height : 1200)
            )
        )
    }

    public func move(toPage page: Int, animated: Bool) {
        let total = max(contentCount, 1)
        let clamped = min(max(page, 1), total)
        let previous = currentPage

        guard let controller = controller(forContentPage: clamped) else {
            currentPage = clamped
            return
        }

        let direction: UIPageViewController.NavigationDirection = {
            switch configuration.direction {
            case .rightToLeft:
                return clamped < previous ? .forward : .reverse
            case .leftToRight, .vertical:
                return clamped > previous ? .forward : .reverse
            }
        }()

        isProgrammaticMove = true
        currentPage = clamped
        pageViewController.setViewControllers(
            [controller],
            direction: direction,
            animated: animated && configuration.animatePageTransitions
        ) { [weak self] _ in
            self?.isProgrammaticMove = false
        }
        preloadAround(contentPage: clamped)
        delegate?.pagedReader(self, didChangePage: clamped)
    }

    public func moveLeft() {
        switch configuration.direction {
        case .rightToLeft:
            advance(+1)
        case .leftToRight, .vertical:
            advance(-1)
        }
    }

    public func moveRight() {
        switch configuration.direction {
        case .rightToLeft:
            advance(-1)
        case .leftToRight, .vertical:
            advance(+1)
        }
    }

    public func sliderMoved(value: CGFloat) {
        _ = ReaderToolbarModel.page(
            forSliderValue: Double(value),
            total: contentCount,
            direction: ReaderSliderDirection(direction: configuration.direction)
        )
    }

    public func sliderStopped(value: CGFloat) {
        let page = ReaderToolbarModel.page(
            forSliderValue: Double(value),
            total: contentCount,
            direction: ReaderSliderDirection(direction: configuration.direction)
        )
        move(toPage: page, animated: false)
    }

    // MARK: - Internals

    private var contentCount: Int {
        pages.filter(\.isContentPage).count
    }

    private var contentPages: [ReaderPage] {
        pages.filter(\.isContentPage)
    }

    private func advance(_ delta: Int) {
        // Advance by slot when double-page, else by single page.
        if usesDoublePages, let slotIndex = DoublePageLayout.slotIndex(containing: currentPage, in: slotModels) {
            let nextSlot = slotIndex + (delta > 0 ? 1 : -1)
            if nextSlot < 0 {
                delegate?.pagedReaderRequestPreviousChapter(self)
                return
            }
            if nextSlot >= slotModels.count {
                delegate?.pagedReaderRequestNextChapter(self)
                return
            }
            move(toPage: slotModels[nextSlot].primaryPage, animated: configuration.animatePageTransitions)
            return
        }

        let target = currentPage + delta
        if target < 1 {
            delegate?.pagedReaderRequestPreviousChapter(self)
        } else if target > contentCount {
            delegate?.pagedReaderRequestNextChapter(self)
        } else {
            move(toPage: target, animated: configuration.animatePageTransitions)
        }
    }

    private func rebuildPageViewController() {
        pageViewController?.willMove(toParent: nil)
        pageViewController?.view.removeFromSuperview()
        pageViewController?.removeFromParent()

        let orientation: UIPageViewController.NavigationOrientation =
            configuration.readingMode == .vertical ? .vertical : .horizontal

        let pvc = UIPageViewController(
            transitionStyle: .scroll,
            navigationOrientation: orientation,
            options: [.interPageSpacing: 0]
        )
        pvc.dataSource = self
        pvc.delegate = self
        addChild(pvc)
        pvc.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(pvc.view)
        NSLayoutConstraint.activate([
            pvc.view.topAnchor.constraint(equalTo: view.topAnchor),
            pvc.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pvc.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pvc.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        pvc.didMove(toParent: self)
        pageViewController = pvc
    }

    private func rebuildPageControllers() {
        slotControllers = []
        slotModels = []

        // Transition pages keep their own single slots at edges.
        let content = contentPages
        let slots = doublePageSlots
        slotModels = slots

        for slot in slots {
            switch slot {
            case .single(let pageIndex):
                let page = content.indices.contains(pageIndex - 1) ? content[pageIndex - 1] : nil
                let vc = PagedPageViewController(slotKind: .page)
                _ = vc.view
                if let page {
                    vc.setPage(page, loader: pageLoader, configuration: configuration)
                }
                slotControllers.append(vc)

            case .spread(let leading, let trailing):
                let leadingPage = content.indices.contains(leading - 1) ? content[leading - 1] : nil
                let trailingPage = content.indices.contains(trailing - 1) ? content[trailing - 1] : nil
                let double = DoublePageSlotViewController(
                    direction: DoublePageSlotViewController.Direction(
                        DoublePageDirection(direction: configuration.direction)
                    )
                )
                _ = double.view
                double.setPages(
                    leading: leadingPage,
                    trailing: trailingPage,
                    loader: pageLoader,
                    configuration: configuration
                )
                slotControllers.append(double)
            }
        }

        // Append transition markers if present in the raw page list.
        for page in pages where page.isTransition {
            let kind: PagedPageViewController.SlotKind =
                page.kind == .previousTransition ? .previousTransition : .nextTransition
            let vc = PagedPageViewController(slotKind: kind)
            _ = vc.view
            vc.setTransitionText(
                page.kind == .previousTransition ? "Previous chapter" : "Next chapter"
            )
            if page.kind == .previousTransition {
                slotControllers.insert(vc, at: 0)
            } else {
                slotControllers.append(vc)
            }
        }
    }

    private func reloadPages(startPage: Int) {
        rebuildPageControllers()
        move(toPage: startPage, animated: false)
    }

    private func controller(forContentPage page: Int) -> UIViewController? {
        if let slotIndex = DoublePageLayout.slotIndex(containing: page, in: slotModels),
           slotControllers.indices.contains(slotIndex) {
            // Account for optional previous-transition controller prepended.
            let transitionOffset = pages.contains(where: { $0.kind == .previousTransition }) ? 1 : 0
            let index = slotIndex + transitionOffset
            return slotControllers[safe: index]
        }
        return slotControllers[safe: page - 1]
    }

    private func contentPage(for controller: UIViewController) -> Int? {
        guard let index = slotControllers.firstIndex(where: { $0 === controller }) else { return nil }
        let transitionOffset = pages.contains(where: { $0.kind == .previousTransition }) ? 1 : 0
        let modelIndex = index - transitionOffset
        if slotModels.indices.contains(modelIndex) {
            return slotModels[modelIndex].primaryPage
        }
        return nil
    }

    private func backgroundUIColor() -> UIColor {
        switch configuration.backgroundColor {
        case .black: return .black
        case .white: return .white
        case .system: return .systemBackground
        case .auto: return .systemBackground
        }
    }

    private func preloadAround(contentPage: Int) {
        let radius = configuration.pagesToPreload
        guard radius > 0 else { return }
        for offset in -radius...radius {
            let target = contentPage + offset
            guard target >= 1, target <= contentCount else { continue }
            _ = controller(forContentPage: target)
        }
    }
}

// MARK: - UIPageViewControllerDataSource

extension PagedReaderViewController: UIPageViewControllerDataSource {
    public func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        guard let index = slotControllers.firstIndex(where: { $0 === viewController }) else { return nil }
        let nextIndex: Int = {
            switch configuration.direction {
            case .rightToLeft:
                return index + 1
            case .leftToRight, .vertical:
                return index - 1
            }
        }()
        return slotControllers[safe: nextIndex]
    }

    public func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        guard let index = slotControllers.firstIndex(where: { $0 === viewController }) else { return nil }
        let nextIndex: Int = {
            switch configuration.direction {
            case .rightToLeft:
                return index - 1
            case .leftToRight, .vertical:
                return index + 1
            }
        }()
        return slotControllers[safe: nextIndex]
    }
}

// MARK: - UIPageViewControllerDelegate

extension PagedReaderViewController: UIPageViewControllerDelegate {
    public func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        guard completed,
              let visible = pageViewController.viewControllers?.first,
              let page = contentPage(for: visible)
        else { return }
        currentPage = page
        preloadAround(contentPage: page)
        if !isProgrammaticMove {
            delegate?.pagedReader(self, didChangePage: page)
        }
    }
}

// MARK: - Safe index

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
#endif
