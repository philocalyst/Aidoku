//
//  WebtoonPageCell.swift
//  AidokuReaderApple
//

#if canImport(UIKit) && !os(watchOS)
import AidokuReaderKit
import UIKit

@MainActor
public final class WebtoonPageCell: UICollectionViewCell {
    public static let reuseIdentifier = "WebtoonPageCell"

    public let pageView = ReaderPageImageView()
    public private(set) var aspectRatio: CGFloat?
    public var onAspectRatioResolved: ((CGFloat) -> Void)?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = .clear
        pageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(pageView)
        NSLayoutConstraint.activate([
            pageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            pageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            pageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            pageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
        pageView.onAspectRatioResolved = { [weak self] ratio in
            self?.aspectRatio = ratio
            self?.onAspectRatioResolved?(ratio)
        }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func prepareForReuse() {
        super.prepareForReuse()
        pageView.prepareForReuse()
        aspectRatio = nil
        onAspectRatioResolved = nil
    }

    public func configure(
        page: ReaderPage,
        loader: (any PageLoader)?,
        configuration: ReaderConfiguration,
        pillarboxScale: CGFloat
    ) {
        pageView.setPage(page, loader: loader, configuration: configuration)
        if pillarboxScale < 1 {
            let inset = contentView.bounds.width * (1 - pillarboxScale) / 2
            pageView.transform = CGAffineTransform(translationX: 0, y: 0)
            // Apply horizontal inset via layout margins.
            contentView.layoutMargins = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
        } else {
            contentView.layoutMargins = .zero
        }
    }
}

@MainActor
public final class WebtoonTransitionCell: UICollectionViewCell {
    public static let reuseIdentifier = "WebtoonTransitionCell"

    public let label = UILabel()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        label.translatesAutoresizingMaskIntoConstraints = false
        label.textAlignment = .center
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.font = .preferredFont(forTextStyle: .title2)
        contentView.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -24),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func configure(text: String) {
        label.text = text
    }
}
#endif
