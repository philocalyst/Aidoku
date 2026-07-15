//
//  PagedPageViewController.swift
//  AidokuReaderApple
//
//  Single page (or chapter-transition) slot for the paged reader.
//

#if canImport(UIKit) && !os(watchOS)
import AidokuReaderKit
import UIKit

@MainActor
public final class PagedPageViewController: UIViewController {
    public enum SlotKind {
        case page
        case previousTransition
        case nextTransition
    }

    public let slotKind: SlotKind
    public private(set) var page: ReaderPage?

    public let zoomContainer = ZoomableScrollContainer()
    public let pageView = ReaderPageImageView()
    public let transitionLabel = UILabel()

    public var onAspectRatioResolved: ((CGFloat) -> Void)?

    public init(slotKind: SlotKind = .page) {
        self.slotKind = slotKind
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        switch slotKind {
        case .page:
            zoomContainer.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(zoomContainer)
            zoomContainer.zoomView = pageView
            pageView.frame = view.bounds
            pageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            pageView.onAspectRatioResolved = { [weak self] ratio in
                self?.onAspectRatioResolved?(ratio)
            }
            NSLayoutConstraint.activate([
                zoomContainer.topAnchor.constraint(equalTo: view.topAnchor),
                zoomContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                zoomContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                zoomContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ])

        case .previousTransition, .nextTransition:
            transitionLabel.translatesAutoresizingMaskIntoConstraints = false
            transitionLabel.textAlignment = .center
            transitionLabel.textColor = .secondaryLabel
            transitionLabel.numberOfLines = 0
            transitionLabel.font = .preferredFont(forTextStyle: .title2)
            view.addSubview(transitionLabel)
            NSLayoutConstraint.activate([
                transitionLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                transitionLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                transitionLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
                transitionLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
            ])
            transitionLabel.text = slotKind == .previousTransition
                ? "Previous chapter"
                : "Next chapter"
        }
    }

    public func setPage(
        _ page: ReaderPage?,
        loader: (any PageLoader)?,
        configuration: ReaderConfiguration
    ) {
        self.page = page
        guard slotKind == .page, let page else {
            pageView.prepareForReuse()
            return
        }
        pageView.frame = view.bounds
        pageView.setPage(page, loader: loader, configuration: configuration)
    }

    public func setTransitionText(_ text: String) {
        transitionLabel.text = text
    }

    public func clear() {
        pageView.prepareForReuse()
        page = nil
    }
}
#endif
