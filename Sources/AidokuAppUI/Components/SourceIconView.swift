//
//  SourceIconView.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

#if canImport(AidokuImages)
import AidokuImages
#endif

public struct SourceIconView: View {
    public var name: String
    public var iconURL: String?
    public var size: Double

    @Environment(\.aidokuTheme) private var theme

    public init(name: String, iconURL: String? = nil, size: Double = 44) {
        self.name = name
        self.iconURL = iconURL
        self.size = size
    }

    public var body: some View {
        ZStack {
            #if canImport(AidokuImages)
            CachedAsyncImage(url: iconURL.flatMap { URL(string: $0) }) { phase in
                switch phase {
                case .success(let imageData):
                    ImageDataView(image: imageData)
                case .failure, .empty:
                    fallback
                }
            }
            #else
            if let iconURL, let url = URL(string: iconURL), !iconURL.isEmpty {
                Image(url)
                    .resizable()
            } else {
                fallback
            }
            #endif
        }
        .frame(width: size, height: size)
        .cornerRadius(Int(size * 0.22))
    }

    private var fallback: some View {
        ZStack {
            theme.accent.opacity(0.2)
            Text(initials)
                .font(.system(size: size * 0.35, weight: .semibold))
                .foregroundColor(theme.accent)
        }
    }

    private var initials: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }
}
