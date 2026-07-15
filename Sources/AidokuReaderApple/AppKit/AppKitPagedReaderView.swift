//
//  AppKitPagedReaderView.swift
//  AidokuReaderApple
//
//  Simple single-page AppKit reader with left/right navigation.
//

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AidokuReaderKit
import AppKit

@MainActor
public final class AppKitPagedReaderView: NSView {
    public private(set) var configuration: ReaderConfiguration
    public private(set) var pages: [ReaderPage] = []
    public private(set) var currentPage: Int = 1
    public var pageLoader: (any PageLoader)?
    public var onPageChanged: ((Int) -> Void)?

    private let imageView = NSImageView()
    private let textView = NSTextView()
    private let scrollView = NSScrollView()
    private let pageLabel = NSTextField(labelWithString: "")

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

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .noBorder
        scrollView.isHidden = true
        textView.isEditable = false
        textView.drawsBackground = false
        scrollView.documentView = textView
        addSubview(scrollView)

        pageLabel.translatesAutoresizingMaskIntoConstraints = false
        pageLabel.textColor = .secondaryLabelColor
        pageLabel.font = .systemFont(ofSize: 11)
        addSubview(pageLabel)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            pageLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            pageLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
    }

    public func apply(configuration: ReaderConfiguration) {
        self.configuration = configuration
        showCurrent()
    }

    public func setPages(_ pages: [ReaderPage], startPage: Int = 1) {
        self.pages = pages.filter(\.isContentPage)
        currentPage = min(max(startPage, 1), max(self.pages.count, 1))
        showCurrent()
    }

    public func moveLeft() {
        switch configuration.direction {
        case .rightToLeft: advance(+1)
        case .leftToRight, .vertical: advance(-1)
        }
    }

    public func moveRight() {
        switch configuration.direction {
        case .rightToLeft: advance(-1)
        case .leftToRight, .vertical: advance(+1)
        }
    }

    public func goTo(page: Int) {
        guard !pages.isEmpty else { return }
        currentPage = min(max(page, 1), pages.count)
        showCurrent()
        onPageChanged?(currentPage)
    }

    private func advance(_ delta: Int) {
        goTo(page: currentPage + delta)
    }

    private func showCurrent() {
        pageLabel.stringValue = pages.isEmpty ? "" : "\(currentPage) / \(pages.count)"
        guard pages.indices.contains(currentPage - 1) else {
            imageView.image = nil
            return
        }
        let page = pages[currentPage - 1]
        if let text = page.text {
            imageView.isHidden = true
            scrollView.isHidden = false
            textView.string = text
            textView.font = .systemFont(ofSize: CGFloat(configuration.textFontSize))
            return
        }
        imageView.isHidden = false
        scrollView.isHidden = true
        Task {
            if let loader = pageLoader, let data = try? await loader.loadPageData(page) {
                await MainActor.run { self.imageView.image = NSImage(data: data.data) }
                return
            }
            if let urlString = page.imageURL, let url = URL(string: urlString),
               let (data, _) = try? await URLSession.shared.data(from: url) {
                await MainActor.run { self.imageView.image = NSImage(data: data) }
            }
        }
    }

    public override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: // left arrow
            moveLeft()
        case 124: // right arrow
            moveRight()
        case 49: // space
            moveRight()
        default:
            super.keyDown(with: event)
        }
    }

    public override var acceptsFirstResponder: Bool { true }
}
#endif
