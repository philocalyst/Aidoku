//
//  ZoomableScrollContainer.swift
//  AidokuReaderApple
//
//  UIScrollView-based pinch/double-tap zoom host (no Texture).
//

#if canImport(UIKit) && !os(watchOS)
import UIKit

/// UIScrollView that centers and zooms a single content view.
@MainActor
public final class ZoomableScrollContainer: UIScrollView, UIScrollViewDelegate {
    public var zoomView: UIView? {
        didSet {
            oldValue?.removeFromSuperview()
            guard let zoomView else { return }
            addSubview(zoomView)
            zoomView.addGestureRecognizer(zoomingTap)
            zoomView.isUserInteractionEnabled = true
            setNeedsLayout()
        }
    }

    public var zoomEnabled: Bool = true {
        didSet {
            isScrollEnabled = zoomEnabled
            zoomingTap.isEnabled = zoomEnabled && doubleTapEnabled
            pinchGestureRecognizer?.isEnabled = zoomEnabled
        }
    }

    public var doubleTapEnabled: Bool = true {
        didSet {
            zoomingTap.isEnabled = zoomEnabled && doubleTapEnabled
        }
    }

    public var onZoomScaleChanged: ((CGFloat) -> Void)?

    private lazy var zoomingTap: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        tap.numberOfTapsRequired = 2
        return tap
    }()

    public override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        maximumZoomScale = 5
        minimumZoomScale = 1
        bouncesZoom = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        insetsLayoutMarginsFromSafeArea = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        centerView()
    }

    public func centerView() {
        let boundsSize = bounds.size
        var frameToCenter = zoomView?.frame ?? .zero

        if frameToCenter.size.width < boundsSize.width {
            frameToCenter.origin.x = (boundsSize.width - frameToCenter.size.width) / 2
        } else {
            frameToCenter.origin.x = 0
        }

        if frameToCenter.size.height < boundsSize.height {
            frameToCenter.origin.y = (boundsSize.height - frameToCenter.size.height) / 2
        } else {
            frameToCenter.origin.y = 0
        }

        zoomView?.frame = frameToCenter
    }

    public func resetZoom(animated: Bool = false) {
        setZoomScale(minimumZoomScale, animated: animated)
    }

    // MARK: - Double tap

    @objc private func handleDoubleTap(_ sender: UITapGestureRecognizer) {
        guard zoomEnabled else { return }
        let location = sender.location(in: sender.view)
        zoom(to: location, animated: true)
    }

    public func zoom(to point: CGPoint, animated: Bool) {
        guard zoomEnabled else { return }
        let current = zoomScale
        let minScale = minimumZoomScale
        let maxScale = maximumZoomScale
        let target: CGFloat = abs(current - minScale) > 0.01 ? minScale : min(maxScale, 2.5)
        let size = bounds.size
        let width = size.width / target
        let height = size.height / target
        let rect = CGRect(
            x: point.x - width / 2,
            y: point.y - height / 2,
            width: width,
            height: height
        )
        zoom(to: rect, animated: animated)
    }

    // MARK: - UIScrollViewDelegate

    public func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        zoomEnabled ? zoomView : nil
    }

    public func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerView()
        onZoomScaleChanged?(scrollView.zoomScale)
    }
}
#endif
