//
//  ReaderSurfaceView.swift
//  AidokuReaderApple
//
//  High-level SCUI entry that picks paged / webtoon / text representables
//  from ReaderViewModel state.
//

import AidokuDomain
import AidokuReaderKit
import Foundation
import SwiftCrossUI

/// Description of which native surface to embed.
public enum ReaderSurfaceKind: String, Sendable, Hashable {
    case paged
    case webtoon
    case text
}

public enum ReaderSurfaceKindResolver {
    public static func resolve(state: ReaderViewModelState) -> ReaderSurfaceKind {
        if state.isTextContent {
            return .text
        }
        switch state.configuration.readingMode {
        case .rtl, .ltr, .vertical:
            return .paged
        case .unknown, .webtoon, .continuous:
            return .webtoon
        }
    }
}

/// Platform-neutral holder used by the host SCUI shell before representables attach.
public struct ReaderSurfaceModel: Sendable {
    public var viewModel: ReaderViewModel
    public var pageLoaderDescription: String

    public init(viewModel: ReaderViewModel, pageLoaderDescription: String = "default") {
        self.viewModel = viewModel
        self.pageLoaderDescription = pageLoaderDescription
    }

    public var surfaceKind: ReaderSurfaceKind {
        ReaderSurfaceKindResolver.resolve(state: viewModel.state)
    }

    public var representableState: ReaderRepresentableState {
        ReaderRepresentableState(
            configuration: viewModel.state.configuration,
            pages: viewModel.state.pages,
            currentPage: viewModel.state.currentPage,
            chapter: viewModel.state.chapter
        )
    }
}
