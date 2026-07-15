//
//  MangaCoverView.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

#if canImport(AidokuImages)
import AidokuImages
#endif

// Cover cells use Foundation.URL for optional remote images.

/// 2:3 cover placeholder with optional remote image via AidokuImages when available.
public struct MangaCoverView: View {
    public var coverURL: String?
    public var width: Double?
    public var height: Double?
    public var bookmarked: Bool
    public var showBorder: Bool

    @Environment(\.aidokuTheme) private var theme

    public init(
        coverURL: String? = nil,
        width: Double? = nil,
        height: Double? = nil,
        bookmarked: Bool = false,
        showBorder: Bool = true
    ) {
        self.coverURL = coverURL
        self.width = width
        self.height = height
        self.bookmarked = bookmarked
        self.showBorder = showBorder
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            coverContent
                .cornerRadius(theme.coverCornerRadius)

            if bookmarked {
                Text("★")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.accent)
                    .padding(6)
            }
        }
        .frame(width: width, height: height)
        .aspectRatio(theme.coverAspectRatio, contentMode: .fit)
    }

    @ViewBuilder
    private var coverContent: some View {
        let url = coverURL.flatMap { URL(string: $0) }
        #if canImport(AidokuImages)
        CachedAsyncImage(url: url) { phase in
            switch phase {
            case .success(let imageData):
                ImageDataView(image: imageData)
                    .aspectRatio(theme.coverAspectRatio, contentMode: .fill)
            case .failure:
                placeholder
            case .empty:
                placeholder
            }
        }
        #else
        if let url {
            Image(url)
                .resizable()
                .aspectRatio(theme.coverAspectRatio, contentMode: .fill)
                .background(theme.placeholderFill)
        } else {
            placeholder
        }
        #endif
    }

    private var placeholder: some View {
        theme.placeholderFill
            .overlay {
                Text("読")
                    .font(.title2)
                    .foregroundColor(theme.secondaryLabel)
            }
            .aspectRatio(theme.coverAspectRatio, contentMode: .fit)
    }
}
