//
//  HomeLinksView.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

public struct HomeLinksView: View {
    public var title: String?
    public var links: [HomeLinkModel]

    @Environment(\.aidokuTheme) private var theme
    @Environment(\.openURL) private var openURL

    public init(title: String?, links: [HomeLinkModel]) {
        self.title = title
        self.links = links
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                TitleView(title: title)
                    .padding(.bottom, 8)
            }
            ForEach(links, id: \.id) { link in
                VStack(spacing: 0) {
                    Button(link.title) {
                        if let urlString = link.url, let url = URL(string: urlString) {
                            openURL(url)
                        }
                    }
                    .padding(.horizontal, theme.contentPadding)
                    .padding(.vertical, 8)
                    Divider()
                }
            }
        }
    }
}
