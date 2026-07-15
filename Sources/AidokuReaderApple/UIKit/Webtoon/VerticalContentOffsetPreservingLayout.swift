//
//  VerticalContentOffsetPreservingLayout.swift
//  AidokuReaderApple
//
//  UICollectionView custom vertical layout that preserves content offset when
//  inserting cells above (infinite chapter scroll). No Texture/AsyncDisplayKit.
//  Ported from iOS/UI/Reader/Readers/Webtoon/VerticalContentOffsetPreservingLayout.swift
//

#if canImport(UIKit) && !os(watchOS)
import UIKit

/// Provides per-index-path heights for the webtoon layout.
@MainActor
public protocol WebtoonHeightProviding: AnyObject {
    func webtoonHeight(for indexPath: IndexPath, width: CGFloat) -> CGFloat
}

@MainActor
public final class VerticalContentOffsetPreservingLayout: UICollectionViewLayout {
    public weak var heightProvider: WebtoonHeightProviding?

    public var spacing: CGFloat = 0 {
        didSet {
            if spacing != oldValue {
                invalidateLayout()
            }
        }
    }

    /// When true, the next prepare will preserve the visual offset after inserting above.
    public var isInsertingCellsAbove: Bool = false {
        didSet {
            if isInsertingCellsAbove {
                contentSizeBeforeInsertingAbove = collectionViewContentSize
            }
        }
    }

    private var contentSizeBeforeInsertingAbove: CGSize?
    private var scale: CGFloat = 1
    private var contentSize: CGSize = .zero
    private var currentAttributes: [IndexPath: UICollectionViewLayoutAttributes] = [:]

    public override var collectionViewContentSize: CGSize { contentSize }

    public override init() {
        super.init()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func setZoomScale(_ scale: CGFloat) {
        self.scale = max(1, scale)
        invalidateLayout()
    }

    public override func prepare() {
        guard let collectionView else { return }

        currentAttributes = [:]
        var origin: CGFloat = 0
        let width = collectionView.bounds.size.width
        guard width > 0 else {
            contentSize = .zero
            return
        }

        let sections = collectionView.numberOfSections
        for section in 0..<sections {
            let items = collectionView.numberOfItems(inSection: section)
            for item in 0..<items {
                let indexPath = IndexPath(item: item, section: section)
                let attributes = UICollectionViewLayoutAttributes(forCellWith: indexPath)
                let height = heightProvider?.webtoonHeight(for: indexPath, width: width)
                    ?? width * 1.414
                attributes.frame = CGRect(x: 0, y: origin, width: width, height: height)
                currentAttributes[indexPath] = attributes
                origin += height + spacing
            }
        }

        // Drop trailing spacing
        if origin > 0 { origin -= spacing }

        let rawSize = CGSize(width: width, height: origin)
        if scale != 1 {
            let transform = CGAffineTransform(scaleX: scale, y: scale)
            contentSize = rawSize.applying(transform)
            for (indexPath, attributes) in currentAttributes {
                let orig = attributes.frame
                let frame = CGRect(
                    x: orig.origin.x / rawSize.width * contentSize.width,
                    y: rawSize.height > 0 ? orig.origin.y / rawSize.height * contentSize.height : 0,
                    width: orig.width * scale,
                    height: orig.height * scale
                )
                attributes.transform = transform
                attributes.center = CGPoint(x: frame.midX, y: frame.midY)
                currentAttributes[indexPath] = attributes
            }
        } else {
            contentSize = rawSize
        }

        if isInsertingCellsAbove, let before = contentSizeBeforeInsertingAbove {
            let delta = contentSize.height - before.height
            let offset = collectionView.contentOffset
            collectionView.contentOffset = CGPoint(x: offset.x, y: offset.y + delta)
            isInsertingCellsAbove = false
            contentSizeBeforeInsertingAbove = nil
        }
    }

    public override func layoutAttributesForElements(in rect: CGRect) -> [UICollectionViewLayoutAttributes]? {
        currentAttributes.values.filter { $0.frame.intersects(rect) }
    }

    public override func layoutAttributesForItem(at indexPath: IndexPath) -> UICollectionViewLayoutAttributes? {
        currentAttributes[indexPath]
    }

    public override func shouldInvalidateLayout(forBoundsChange newBounds: CGRect) -> Bool {
        guard let collectionView else { return false }
        return collectionView.bounds.width != newBounds.width
    }

    public override func invalidationContext(
        forBoundsChange newBounds: CGRect
    ) -> UICollectionViewLayoutInvalidationContext {
        let context = super.invalidationContext(forBoundsChange: newBounds)
        if let collectionView, collectionView.bounds.width != newBounds.width {
            invalidateLayout()
        }
        return context
    }
}
#endif
