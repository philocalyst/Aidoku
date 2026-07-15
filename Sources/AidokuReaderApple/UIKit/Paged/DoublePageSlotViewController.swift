//
//  DoublePageSlotViewController.swift
//  AidokuReaderApple
//
//  Two-page spread host (ported structure from ReaderDoublePageViewController).
//  No Texture — pure UIKit stack + ZoomableScrollContainer.
//

#if canImport(UIKit) && !os(watchOS)
import AidokuReaderKit
import UIKit

/// Hosts two `PagedPageViewController`s side-by-side for double-page mode.
@MainActor
public final class DoublePageSlotViewController: UIViewController {
    public enum Direction {
        case leftToRight
        case rightToLeft

        public init(_ direction: DoublePageDirection) {
            switch direction {
            case .leftToRight: self = .leftToRight
            case .rightToLeft: self = .rightToLeft
            }
        }
    }

    public let firstPageController: PagedPageViewController
    public let secondPageController: PagedPageViewController
    public private(set) var direction: Direction

    private let zoomContainer = ZoomableScrollContainer()
    private let pageStack = UIStackView()

    public init(
        first: PagedPageViewController = PagedPageViewController(slotKind: .page),
        second: PagedPageViewController = PagedPageViewController(slotKind: .page),
        direction: Direction = .leftToRight
    ) {
        self.firstPageController = first
        self.secondPageController = second
        self.direction = direction
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        zoomContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(zoomContainer)
        NSLayoutConstraint.activate([
            zoomContainer.topAnchor.constraint(equalTo: view.topAnchor),
            zoomContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            zoomContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            zoomContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        pageStack.axis = .horizontal
        pageStack.distribution = .fillEqually
        pageStack.alignment = .center
        pageStack.translatesAutoresizingMaskIntoConstraints = false

        addChild(firstPageController)
        addChild(secondPageController)
        firstPageController.view.translatesAutoresizingMaskIntoConstraints = false
        secondPageController.view.translatesAutoresizingMaskIntoConstraints = false

        arrangeStack()
        zoomContainer.zoomView = pageStack

        firstPageController.didMove(toParent: self)
        secondPageController.didMove(toParent: self)

        // Size stack to the viewport so fillEqually works.
        NSLayoutConstraint.activate([
            pageStack.widthAnchor.constraint(equalTo: zoomContainer.widthAnchor),
            pageStack.heightAnchor.constraint(equalTo: zoomContainer.heightAnchor),
        ])
    }

    public func setDirection(_ direction: Direction) {
        guard self.direction != direction else { return }
        self.direction = direction
        arrangeStack()
    }

    public func setPages(
        leading: ReaderPage?,
        trailing: ReaderPage?,
        loader: (any PageLoader)?,
        configuration: ReaderConfiguration
    ) {
        let dir = DoublePageDirection(
            direction: configuration.direction
        )
        setDirection(Direction(dir))

        let (leftPage, rightPage): (ReaderPage?, ReaderPage?) = {
            switch direction {
            case .leftToRight:
                return (leading, trailing)
            case .rightToLeft:
                return (trailing, leading)
            }
        }()

        firstPageController.setPage(leftPage, loader: loader, configuration: configuration)
        secondPageController.setPage(rightPage, loader: loader, configuration: configuration)
    }

    private func arrangeStack() {
        pageStack.arrangedSubviews.forEach { pageStack.removeArrangedSubview($0) }
        switch direction {
        case .leftToRight:
            pageStack.addArrangedSubview(firstPageController.view)
            pageStack.addArrangedSubview(secondPageController.view)
        case .rightToLeft:
            // Controllers stay first/second logically; visual swap is via page assignment.
            pageStack.addArrangedSubview(firstPageController.view)
            pageStack.addArrangedSubview(secondPageController.view)
        }
    }
}
#endif
