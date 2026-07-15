//
//  ReaderPageImageView.swift
//  AidokuReaderApple
//
//  Single page image / text surface loaded via PageLoader.
//

#if canImport(UIKit) && !os(watchOS)
import AidokuReaderKit
import UIKit

@MainActor
public final class ReaderPageImageView: UIView {
    public let imageView = UIImageView()
    public let progressView = UIActivityIndicatorView(style: .medium)
    public let textView = UITextView()
    public let reloadButton = UIButton(type: .system)

    public private(set) var page: ReaderPage?
    public private(set) var aspectRatio: CGFloat?
    public var onAspectRatioResolved: ((CGFloat) -> Void)?
    public var onLoadFinished: ((Bool) -> Void)?

    private var loadTask: Task<Void, Never>?
    private weak var pageLoader: (any PageLoader)?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configure() {
        backgroundColor = .clear

        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)

        textView.isEditable = false
        textView.isScrollEnabled = false
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        textView.isHidden = true
        textView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(textView)

        progressView.hidesWhenStopped = true
        progressView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(progressView)

        reloadButton.setTitle("Reload", for: .normal)
        reloadButton.isHidden = true
        reloadButton.addTarget(self, action: #selector(reloadTapped), for: .touchUpInside)
        reloadButton.translatesAutoresizingMaskIntoConstraints = false
        addSubview(reloadButton)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),

            textView.topAnchor.constraint(equalTo: topAnchor),
            textView.leadingAnchor.constraint(equalTo: leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: bottomAnchor),

            progressView.centerXAnchor.constraint(equalTo: centerXAnchor),
            progressView.centerYAnchor.constraint(equalTo: centerYAnchor),

            reloadButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            reloadButton.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    public func prepareForReuse() {
        loadTask?.cancel()
        loadTask = nil
        page = nil
        aspectRatio = nil
        imageView.image = nil
        textView.text = nil
        textView.isHidden = true
        imageView.isHidden = false
        reloadButton.isHidden = true
        progressView.stopAnimating()
    }

    public func setPage(
        _ page: ReaderPage,
        loader: (any PageLoader)?,
        configuration: ReaderConfiguration
    ) {
        prepareForReuse()
        self.page = page
        self.pageLoader = loader

        if let text = page.text, page.kind == .text || page.isTextPage {
            showText(text, configuration: configuration)
            onLoadFinished?(true)
            return
        }

        // Prefer remote/async load via PageLoader; fall back to URL data.
        progressView.startAnimating()
        loadTask = Task { [weak self] in
            guard let self else { return }
            let success = await self.loadImage(for: page, loader: loader)
            await MainActor.run {
                self.progressView.stopAnimating()
                self.reloadButton.isHidden = success
                self.onLoadFinished?(success)
            }
        }
    }

    private func showText(_ text: String, configuration: ReaderConfiguration) {
        imageView.isHidden = true
        textView.isHidden = false
        textView.text = text
        let size = CGFloat(configuration.textFontSize)
        if configuration.textFontFamily == "System" {
            textView.font = .systemFont(ofSize: size)
        } else {
            textView.font = UIFont(name: configuration.textFontFamily, size: size) ?? .systemFont(ofSize: size)
        }
        textView.textContainer.lineFragmentPadding = CGFloat(configuration.textHorizontalPadding)
    }

    private func loadImage(for page: ReaderPage, loader: (any PageLoader)?) async -> Bool {
        if let loader, let pageData = try? await loader.loadPageData(page) {
            return await applyData(pageData.data)
        }

        if let base64 = page.base64, let data = Data(base64Encoded: base64) {
            return await applyData(data)
        }

        if let urlString = page.imageURL, let url = URL(string: urlString) {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                return await applyData(data)
            } catch {
                return false
            }
        }

        // zip entries require host-side PageLoader
        if page.zipURL != nil {
            return false
        }

        return false
    }

    private func applyData(_ data: Data) async -> Bool {
        guard let image = UIImage(data: data) else { return false }
        await MainActor.run {
            self.imageView.isHidden = false
            self.textView.isHidden = true
            self.imageView.image = image
            if image.size.width > 0 {
                let ratio = image.size.height / image.size.width
                self.aspectRatio = ratio
                self.onAspectRatioResolved?(ratio)
            }
        }
        return true
    }

    @objc private func reloadTapped() {
        guard let page else { return }
        setPage(page, loader: pageLoader, configuration: .default)
    }

    public func estimatedHeight(forWidth width: CGFloat, defaultRatio: CGFloat = 1.414) -> CGFloat {
        let ratio = aspectRatio ?? defaultRatio
        return width * ratio
    }
}
#endif
