//
//  DesktopPagedReader.swift
//  AidokuReaderDesktop
//
//  Paged (LTR / RTL / vertical) layout plan shared by Gtk / WinUI / pure SCUI.
//

import AidokuReaderKit
import Foundation

/// One visual page (or spread) in a desktop paged reader.
public struct DesktopPagedSlot: Sendable, Hashable {
    public var slot: DoublePageSlot
    public var leading: ReaderPage?
    public var trailing: ReaderPage?

    public init(slot: DoublePageSlot, leading: ReaderPage? = nil, trailing: ReaderPage? = nil) {
        self.slot = slot
        self.leading = leading
        self.trailing = trailing
    }

    public var primaryPageIndex: Int { slot.primaryPage }
}

/// Pure paged layout description for desktop backends.
public struct DesktopPagedDocumentPlan: Sendable, Hashable {
    public var slots: [DesktopPagedSlot]
    public var currentSlotIndex: Int
    public var direction: ReadingDirection
    public var background: ReaderBackgroundColor
    public var animateTransitions: Bool

    public init(
        slots: [DesktopPagedSlot] = [],
        currentSlotIndex: Int = 0,
        direction: ReadingDirection = .rightToLeft,
        background: ReaderBackgroundColor = .black,
        animateTransitions: Bool = true
    ) {
        self.slots = slots
        self.currentSlotIndex = currentSlotIndex
        self.direction = direction
        self.background = background
        self.animateTransitions = animateTransitions
    }

    public var currentSlot: DesktopPagedSlot? {
        slots.indices.contains(currentSlotIndex) ? slots[currentSlotIndex] : nil
    }

    public static func build(
        from model: DesktopReaderModel,
        viewport: ReaderSize? = nil
    ) -> DesktopPagedDocumentPlan {
        let state = model.viewModel.state
        let content = state.contentPages
        let size = viewport ?? model.viewport.size
        let rawSlots = DoublePageLayout.slots(
            totalPages: content.count,
            configuration: state.configuration,
            viewport: size.width > 0 ? size : ReaderSize(width: 800, height: 1200)
        )

        let mapped: [DesktopPagedSlot] = rawSlots.map { slot in
            switch slot {
            case .single(let page):
                let p = content.indices.contains(page - 1) ? content[page - 1] : nil
                return DesktopPagedSlot(slot: slot, leading: p, trailing: nil)
            case .spread(let leading, let trailing):
                let l = content.indices.contains(leading - 1) ? content[leading - 1] : nil
                let t = content.indices.contains(trailing - 1) ? content[trailing - 1] : nil
                return DesktopPagedSlot(slot: slot, leading: l, trailing: t)
            }
        }

        let currentIndex = DoublePageLayout.slotIndex(
            containing: state.currentPage,
            in: rawSlots
        ) ?? 0

        return DesktopPagedDocumentPlan(
            slots: mapped,
            currentSlotIndex: currentIndex,
            direction: state.configuration.direction,
            background: state.configuration.backgroundColor,
            animateTransitions: state.configuration.animatePageTransitions
        )
    }

    public func advancing(_ delta: Int) -> DesktopPagedDocumentPlan {
        var copy = self
        guard !slots.isEmpty else { return copy }
        copy.currentSlotIndex = min(max(currentSlotIndex + delta, 0), slots.count - 1)
        return copy
    }
}

/// Description bag for hosts that want a paged (not scroll) desktop surface.
public struct DesktopPagedReaderDescription: Sendable {
    public var model: DesktopReaderModel
    public var plan: DesktopPagedDocumentPlan

    public init(model: DesktopReaderModel = DesktopReaderModel()) {
        self.model = model
        self.plan = DesktopPagedDocumentPlan.build(from: model)
    }

    public mutating func rebuild() {
        plan = DesktopPagedDocumentPlan.build(from: model)
    }
}
