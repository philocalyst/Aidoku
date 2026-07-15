//
//  AppKitScrollReaderView.swift
//  AidokuReaderApple
//
//  AppKit continuous/webtoon scroll surface for macOS desktop / SCUI AppKit backend.
//

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AidokuDomain
import AidokuReaderKit
import AppKit

@MainActor
public final class AppKitScrollReaderView: NSView {
    public private(set) var configuration: ReaderConfiguration
    public private(set) var pages: [ReaderPage] = []
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: ((Int, Double?) -> Void)?

    private let scrollView = NSScrollView()
    private let documentView = NSStackView()
    private var imageViews: [NSImageView] = []
    private var currentPage: Int = 1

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
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        addSubview(scrollView)

        documentView.orientation = .vertical
        documentView.alignment = .centerX
        documentView.spacing = CGFloat(configuration.webtoonPageSpacing)
        documentView.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        scrollView.documentView = documentView

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(scrollBoundsChanged),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
        scrollView.contentView.postsBoundsChangedNotifications = true
    }

    public func apply(configuration: ReaderConfiguration) {
        self.configuration = configuration
        documentView.spacing = CGFloat(configuration.webtoonPageSpacing)
        rebuild()
    }

    public func setPages(_ pages: [ReaderPage], startPage: Int = 1) {
        self.pages = pages
        rebuild()
        scrollTo(page: max(1, startPage))
    }

    public func scrollTo(page: Int) {
        let content = pages.filter(\.isContentPage)
        guard !content.isEmpty else { return }
        let clamped = min(max(page, 1), content.count)
        currentPage = clamped
        let index = clamped - 1
        if imageViews.indices.contains(index) {
            let target = imageViews[index]
            target.scrollToVisible(target.bounds)
        }
        reportProgress()
    }

    public func moveNext() {
        scrollTo(page: currentPage + 1)
    }

    public func movePrevious() {
        scrollTo(page: currentPage - 1)
    }

    private func rebuild() {
        imageViews.forEach { $0.removeFromSuperview() }
        imageViews = []
        documentView.arrangedSubviews.forEach {
            documentView.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let width = max(bounds.width, 400)
        for page in pages where page.isContentPage {
            if let text = page.text {
                let label = NSTextField(wrappingLabelWithString: text)
                label.preferredMaxLayoutWidth = width - 48
                label.font = .systemFont(ofSize: CGFloat(configuration.textFontSize))
                documentView.addArrangedSubview(label)
                continue
            }
            let imageView = NSImageView()
            imageView.imageScaling = .scaleProportionallyUpOrDown
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.widthAnchor.constraint(equalToConstant: width).isActive = true
            imageView.heightAnchor.constraint(equalToConstant: width * 1.414).isActive = true
            documentView.addArrangedSubview(imageView)
            imageViews.append(imageView)
            loadImage(for: page, into: imageView, width: width)
        }

        documentView.setFrameSize(
            NSSize(
                width: width,
                height: documentView.fittingSize.height
            )
        )
    }

    private func loadImage(for page: ReaderPage, into imageView: NSImageView, width: CGFloat) {
        Task {
            if let loader = pageLoader, let data = try? await loader.loadPageData(page) {
                await MainActor.run {
                    if let image = NSImage(data: data.data) {
                        imageView.image = image
                        self.updateHeight(imageView, image: image, width: width)
                    }
                }
                return
            }
            if let urlString = page.imageURL, let url = URL(string: urlString) {
                if let (data, _) = try? await URLSession.shared.data(from: url),
                   let image = NSImage(data: data) {
                    await MainActor.run {
                        imageView.image = image
                        self.updateHeight(imageView, image: image, width: width)
                    }
                }
            }
        }
    }

    private func updateHeight(_ imageView: NSImageView, image: NSImage, width: CGFloat) {
        let ratio = image.size.width > 0 ? image.size.height / image.size.width : 1.414
        for constraint in imageView.constraints where constraint.firstAttribute == .height {
            constraint.constant = width * ratio
        }
        documentView.setFrameSize(
            NSSize(width: width, height: documentView.fittingSize.height)
        )
    }

    @objc private func scrollBoundsChanged() {
        reportProgress()
    }

    private func reportProgress() {
        let visibleY = scrollView.contentView.bounds.minY
        let height = max(documentView.bounds.height, 1)
        let position = Double(min(max(visibleY / height, 0), 1))
        // Approximate page from image view frames.
        if let index = imageViews.firstIndex(where: { $0.frame.maxY >= visibleY + 1 }) {
            currentPage = index + 1
        }
        onPageChanged?(currentPage, position)
    }
}
#endif
