//
//  TextReaderViewController.swift
//  AidokuReaderApple
//
//  Markdown / plain-text chapter reader (scroll + simple paged styles).
//

#if canImport(UIKit) && !os(watchOS)
import AidokuDomain
import AidokuReaderKit
import UIKit

@MainActor
public protocol TextReaderDelegate: AnyObject {
    func textReader(_ reader: TextReaderViewController, didChangePage page: Int, position: Double?)
    func textReaderRequestNextChapter(_ reader: TextReaderViewController)
    func textReaderRequestPreviousChapter(_ reader: TextReaderViewController)
    func textReaderToggleBars(_ reader: TextReaderViewController)
}

@MainActor
public final class TextReaderViewController: UIViewController {
    public weak var delegate: TextReaderDelegate?

    public private(set) var configuration: ReaderConfiguration
    public private(set) var pages: [ReaderPage] = []
    public private(set) var currentPage: Int = 1
    public var pageLoader: (any PageLoader)?

    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private var textViews: [UITextView] = []

    /// Approximate pages for progress (viewport-height slices of content).
    private var estimatedPageCount: Int = 1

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
        view.backgroundColor = .systemBackground

        scrollView.delegate = self
        scrollView.alwaysBounceVertical = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stackView.axis = .vertical
        stackView.spacing = 0
        stackView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stackView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        recomputeEstimatedPages()
    }

    // MARK: - Public API

    public func apply(configuration: ReaderConfiguration) {
        self.configuration = configuration
        rebuildContent()
    }

    public func setPages(_ pages: [ReaderPage], startPage: Int = 1) {
        self.pages = pages
        rebuildContent()
        scrollTo(page: max(1, startPage), animated: false)
    }

    public func scrollTo(page: Int, animated: Bool) {
        recomputeEstimatedPages()
        let clamped = min(max(page, 1), max(estimatedPageCount, 1))
        currentPage = clamped
        let pageHeight = max(view.bounds.height, 1)
        let offsetY = CGFloat(clamped - 1) * pageHeight
        scrollView.setContentOffset(CGPoint(x: 0, y: offsetY), animated: animated)
        reportProgress()
    }

    public func moveLeft() {
        scrollTo(page: currentPage - 1, animated: configuration.animatePageTransitions)
    }

    public func moveRight() {
        scrollTo(page: currentPage + 1, animated: configuration.animatePageTransitions)
    }

    public func sliderMoved(value: CGFloat) {
        let page = ReaderToolbarModel.page(
            forSliderValue: Double(value),
            total: estimatedPageCount,
            direction: .forward
        )
        scrollTo(page: page, animated: false)
    }

    public func sliderStopped(value: CGFloat) {
        sliderMoved(value: value)
    }

    // MARK: - Content

    private func rebuildContent() {
        textViews.forEach { $0.removeFromSuperview() }
        textViews = []
        stackView.arrangedSubviews.forEach {
            stackView.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        let contentPages = pages.filter { $0.isTextPage || $0.kind == .text || $0.text != nil }
        let sourcePages = contentPages.isEmpty ? pages.filter(\.isContentPage) : contentPages

        for page in sourcePages {
            let textView = makeTextView()
            if let text = page.text {
                applyMarkdownish(text, to: textView)
            } else if let url = page.imageURL {
                textView.text = url
            } else {
                textView.text = ""
            }
            stackView.addArrangedSubview(textView)
            textViews.append(textView)
        }

        recomputeEstimatedPages()
    }

    private func makeTextView() -> UITextView {
        let tv = UITextView()
        tv.isEditable = false
        tv.isScrollEnabled = false
        tv.backgroundColor = .clear
        tv.textContainerInset = UIEdgeInsets(
            top: 16,
            left: CGFloat(configuration.textHorizontalPadding),
            bottom: 16,
            right: CGFloat(configuration.textHorizontalPadding)
        )
        let size = CGFloat(configuration.textFontSize)
        if configuration.textFontFamily == "System" {
            tv.font = .systemFont(ofSize: size)
        } else {
            tv.font = UIFont(name: configuration.textFontFamily, size: size) ?? .systemFont(ofSize: size)
        }
        // Approximate line spacing via paragraph style on attributed text when set.
        return tv
    }

    /// Lightweight markdown-ish rendering without MarkdownUI dependency.
    private func applyMarkdownish(_ text: String, to textView: UITextView) {
        let size = CGFloat(configuration.textFontSize)
        let font = configuration.textFontFamily == "System"
            ? UIFont.systemFont(ofSize: size)
            : (UIFont(name: configuration.textFontFamily, size: size) ?? .systemFont(ofSize: size))
        let bold = UIFont.boldSystemFont(ofSize: size)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = CGFloat(configuration.textLineSpacing)

        let attributed = NSMutableAttributedString()
        let lines = text.components(separatedBy: "\n")
        for (i, line) in lines.enumerated() {
            var content = line
            var lineFont = font
            if line.hasPrefix("# ") {
                content = String(line.dropFirst(2))
                lineFont = .boldSystemFont(ofSize: size + 8)
            } else if line.hasPrefix("## ") {
                content = String(line.dropFirst(3))
                lineFont = .boldSystemFont(ofSize: size + 4)
            } else if line.hasPrefix("### ") {
                content = String(line.dropFirst(4))
                lineFont = bold
            }

            // Very small **bold** support.
            let ns = NSMutableAttributedString(
                string: content + (i < lines.count - 1 ? "\n" : ""),
                attributes: [
                    .font: lineFont,
                    .paragraphStyle: paragraph,
                    .foregroundColor: UIColor.label,
                ]
            )
            applyBoldMarkers(in: ns, boldFont: bold)
            attributed.append(ns)
        }
        textView.attributedText = attributed
    }

    private func applyBoldMarkers(in string: NSMutableAttributedString, boldFont: UIFont) {
        let pattern = "\\*\\*(.+?)\\*\\*"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return }
        let full = string.string as NSString
        let matches = regex.matches(in: string.string, range: NSRange(location: 0, length: full.length))
        // Apply from back to front so ranges stay valid while deleting markers.
        for match in matches.reversed() {
            let inner = match.range(at: 1)
            string.addAttribute(.font, value: boldFont, range: inner)
            // Remove trailing **
            string.replaceCharacters(in: NSRange(location: match.range.location + match.range.length - 2, length: 2), with: "")
            // Remove leading **
            string.replaceCharacters(in: NSRange(location: match.range.location, length: 2), with: "")
        }
    }

    private func recomputeEstimatedPages() {
        let pageHeight = max(view.bounds.height, 1)
        let contentHeight = max(scrollView.contentSize.height, stackView.bounds.height)
        estimatedPageCount = max(1, Int(ceil(contentHeight / pageHeight)))
    }

    private func reportProgress() {
        let height = max(scrollView.contentSize.height - scrollView.bounds.height, 1)
        let position = Double(min(max(scrollView.contentOffset.y / height, 0), 1))
        delegate?.textReader(self, didChangePage: currentPage, position: position)
    }
}

extension TextReaderViewController: UIScrollViewDelegate {
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        let pageHeight = max(view.bounds.height, 1)
        let page = Int(round(scrollView.contentOffset.y / pageHeight)) + 1
        let clamped = min(max(page, 1), max(estimatedPageCount, 1))
        if clamped != currentPage {
            currentPage = clamped
            reportProgress()
        }

        // Near end → next chapter
        let remaining = scrollView.contentSize.height - (scrollView.contentOffset.y + scrollView.bounds.height)
        if remaining < pageHeight * 0.25 {
            // Host may ignore if already loading.
        }
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        if configuration.hideBarsOnSwipe {
            delegate?.textReaderToggleBars(self)
        }
    }
}
#endif
