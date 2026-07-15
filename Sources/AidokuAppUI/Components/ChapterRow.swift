//
//  ChapterRow.swift
//  AidokuAppUI
//

import AidokuDomain
import Foundation
import SwiftCrossUI

public struct ChapterRow: View {
    public var chapter: ChapterDTO
    public var read: Bool
    public var progressPage: Int?
    public var downloaded: Bool
    public var downloadProgress: Double?

    @Environment(\.aidokuTheme) private var theme

    public init(
        chapter: ChapterDTO,
        read: Bool = false,
        progressPage: Int? = nil,
        downloaded: Bool = false,
        downloadProgress: Double? = nil
    ) {
        self.chapter = chapter
        self.read = read
        self.progressPage = progressPage
        self.downloaded = downloaded
        self.downloadProgress = downloadProgress
    }

    public var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(formattedTitle)
                    .font(.system(size: 16))
                    .foregroundColor(read || chapter.locked ? theme.secondaryLabel : Color.adaptive(light: .black, dark: .white))
                    .lineLimit(1)

                if let subtitle = formattedSubtitle {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundColor(theme.secondaryLabel)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)

            trailingAccessory
        }
        .padding(.vertical, theme.rowVerticalPadding)
    }

    private var formattedTitle: String {
        if let number = chapter.chapterNumber {
            if let title = chapter.title, !title.isEmpty, title != "Chapter \(Int(number))" {
                return "Ch. \(format(number)) - \(title)"
            }
            return "Chapter \(format(number))"
        }
        return chapter.title ?? "Chapter"
    }

    private var formattedSubtitle: String? {
        var parts: [String] = []
        if let date = chapter.dateUploaded {
            parts.append(Self.shortDate.string(from: date))
        }
        if let scanlator = chapter.scanlator, !scanlator.isEmpty {
            parts.append(scanlator)
        }
        if let progressPage {
            parts.append("Page \(progressPage)")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " • ")
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if chapter.locked && !downloaded {
            Text("🔒")
                .font(.caption)
                .foregroundColor(theme.secondaryLabel)
        } else if downloaded {
            Text("↓")
                .font(.caption)
                .foregroundColor(theme.secondaryLabel)
        } else if let downloadProgress {
            ProgressRing(progress: downloadProgress)
                .frame(width: 16, height: 16)
        }
    }

    private func format(_ value: Float) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%g", value)
    }

    private static let shortDate: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()
}
