//
//  ReaderToolbarChromeView.swift
//  AidokuReaderApple
//

#if canImport(UIKit) && !os(watchOS)
import AidokuReaderKit
import UIKit

/// Bottom toolbar chrome: page slider + labels, driven by `ReaderToolbarModel`.
@MainActor
public final class ReaderToolbarChromeView: UIView {
    public let slider = UISlider()
    public let currentPageLabel = UILabel()
    public let pagesLeftLabel = UILabel()
    public let incognitoLabel = UILabel()

    public var onSliderChanged: ((Double) -> Void)?
    public var onSliderEnded: ((Double) -> Void)?

    private var model = ReaderToolbarModel()
    private var isSliding = false

    public override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configure() {
        incognitoLabel.font = .systemFont(ofSize: 10)
        incognitoLabel.textColor = .secondaryLabel
        incognitoLabel.text = "Incognito"
        incognitoLabel.isHidden = true

        currentPageLabel.font = .systemFont(ofSize: 10)
        currentPageLabel.textAlignment = .center

        pagesLeftLabel.font = .systemFont(ofSize: 10)
        pagesLeftLabel.textColor = .secondaryLabel
        pagesLeftLabel.textAlignment = .right

        slider.minimumValue = 0
        slider.maximumValue = 1
        slider.addTarget(self, action: #selector(sliderMoved), for: .valueChanged)
        slider.addTarget(self, action: #selector(sliderEnded), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        for view in [incognitoLabel, currentPageLabel, pagesLeftLabel, slider] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }

        NSLayoutConstraint.activate([
            slider.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            slider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            slider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),

            incognitoLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            incognitoLabel.bottomAnchor.constraint(equalTo: bottomAnchor),

            currentPageLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            currentPageLabel.bottomAnchor.constraint(equalTo: bottomAnchor),

            pagesLeftLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            pagesLeftLabel.bottomAnchor.constraint(equalTo: bottomAnchor),

            heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    public func apply(_ model: ReaderToolbarModel) {
        self.model = model
        if !isSliding {
            slider.value = Float(model.sliderValue)
            // Semantic flip for RTL-style reverse slider.
            slider.semanticContentAttribute = model.sliderDirection == .backward
                ? .forceRightToLeft
                : .forceLeftToRight
        }
        currentPageLabel.text = model.pageLabel
        pagesLeftLabel.text = model.pagesLeftLabel
        incognitoLabel.isHidden = !model.isIncognito
        isHidden = model.barsHidden
    }

    @objc private func sliderMoved() {
        isSliding = true
        onSliderChanged?(Double(slider.value))
        let page = ReaderToolbarModel.page(
            forSliderValue: Double(slider.value),
            total: model.totalPages,
            direction: model.sliderDirection
        )
        currentPageLabel.text = "\(page) / \(model.totalPages)"
    }

    @objc private func sliderEnded() {
        isSliding = false
        onSliderEnded?(Double(slider.value))
    }
}
#endif
