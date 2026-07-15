//
//  SettingsCatalog.swift
//  AidokuAppUI
//

import Foundation

/// Full settings tree — mirrors iOS Settings.swift via SettingDescriptor engine.
public enum SettingsCatalog {
    public static let root: [SettingDescriptor] = [
        .init(value: .group(footer: nil, items: [
            .init(
                key: "General.incognitoMode",
                title: "Incognito Mode",
                value: .toggle(subtitle: "Pause reading history while enabled")
            ),
        ])),
        .init(value: .group(footer: nil, items: [
            .init(
                title: "Appearance",
                value: .page(page: .appearance, items: appearance),
                iconSystemName: "textformat",
                iconColorName: "blue"
            ),
            .init(
                title: "Library",
                value: .page(page: .library, items: library),
                iconSystemName: "books",
                iconColorName: "red"
            ),
            .init(
                title: "Reader",
                value: .page(page: .reader, items: reader),
                iconSystemName: "book",
                iconColorName: "green"
            ),
            .init(
                title: "Tracking",
                value: .page(page: .tracking, items: []),
                iconSystemName: "clock",
                iconColorName: "orange"
            ),
            .init(
                title: "iCloud Sync",
                value: .page(page: .icloud, items: icloud),
                iconSystemName: "icloud",
                iconColorName: "blue"
            ),
            .init(
                title: "Advanced",
                value: .page(page: .advanced, items: advanced),
                iconSystemName: "gear",
                iconColorName: "gray"
            ),
        ])),
        .init(value: .group(footer: nil, items: [
            .init(title: "About", value: .page(page: .about, items: [])),
            .init(title: "Insights", value: .page(page: .insights, items: [])),
            .init(title: "Source Lists", value: .page(page: .sourceLists, items: [])),
            .init(title: "Backups", value: .page(page: .backups, items: [])),
            .init(title: "Downloads", value: .page(page: .downloads, items: download)),
        ])),
    ]

    public static let appearance: [SettingDescriptor] = [
        .init(value: .group(footer: nil, items: [
            .init(
                key: "General.appearance",
                title: "Appearance",
                value: .segment(options: ["Light", "Dark"]),
                requiresFalse: "General.useSystemAppearance"
            ),
            .init(
                key: "General.useSystemAppearance",
                title: "Use System Appearance",
                value: .toggle()
            ),
        ])),
    ]

    public static let library: [SettingDescriptor] = [
        .init(value: .group(footer: nil, items: [
            .init(key: "Library.opensReaderView", title: "Open Reader View", value: .toggle()),
            .init(key: "Library.resumeLastOpenedChapter", title: "Resume Last Opened Chapter", value: .toggle()),
            .init(key: "Library.unreadChapterBadges", title: "Unread Chapter Badges", value: .toggle()),
            .init(key: "Library.downloadedChapterBadges", title: "Downloaded Chapter Badges", value: .toggle()),
            .init(
                key: "Library.pinTitles",
                title: "Pin Titles",
                value: .select(
                    values: ["none", "updated", "unread"],
                    titles: ["None", "Updated", "Unread"]
                )
            ),
        ])),
        .init(value: .group(footer: nil, items: [
            .init(key: "Library.lockLibrary", title: "Lock Library", value: .toggle()),
            .init(key: "History.lockHistoryTab", title: "Lock History Tab", value: .toggle()),
        ])),
        .init(
            title: "Categories",
            value: .group(footer: nil, items: [
                .init(title: "Categories", value: .page(page: .categories, items: [])),
                .init(title: "Filter Groups", value: .page(page: .filterGroups, items: [])),
            ])
        ),
        .init(
            title: "Library Updating",
            value: .group(footer: "Notifications require system permission.", items: [
                .init(
                    key: "Library.updateInterval",
                    title: "Update Interval",
                    value: .select(
                        values: ["never", "12hours", "daily", "2days", "weekly"],
                        titles: ["Never", "Every 12 Hours", "Daily", "Every 2 Days", "Weekly"]
                    )
                ),
                .init(key: "Library.updateOnlyOnWifi", title: "Only Update on Wi-Fi", value: .toggle()),
                .init(key: "Library.refreshMetadata", title: "Refresh Metadata", value: .toggle()),
                .init(key: "Library.notifyNewChapters", title: "New Chapter Notifications", value: .toggle()),
            ])
        ),
    ]

    public static let reader: [SettingDescriptor] = [
        .init(value: .group(footer: nil, items: [
            .init(
                key: "Reader.readingMode",
                title: "Reading Mode",
                value: .select(
                    values: ["default", "auto", "rtl", "ltr", "vertical", "webtoon", "continuous"],
                    titles: ["Default", "Automatic", "RTL", "LTR", "Vertical", "Webtoon", "Continuous"]
                )
            ),
            .init(key: "Reader.skipDuplicateChapters", title: "Skip Duplicate Chapters", value: .toggle()),
            .init(key: "Reader.downsampleImages", title: "Downsample Images", value: .toggle()),
            .init(key: "Reader.cropBorders", title: "Crop Borders", value: .toggle()),
            .init(key: "Reader.disableDoubleTap", title: "Disable Double Tap Zoom", value: .toggle()),
            .init(key: "Reader.hideBarsOnSwipe", title: "Hide Bars on Swipe", value: .toggle()),
        ])),
        .init(
            title: "Tap Zones",
            value: .group(footer: nil, items: [
                .init(title: "Tap Zones", value: .page(page: .tapZones, items: [])),
                .init(key: "Reader.invertTapZones", title: "Invert Tap Zones", value: .toggle()),
                .init(key: "Reader.animatePageTransitions", title: "Animate Page Transitions", value: .toggle()),
            ])
        ),
    ]

    public static let icloud: [SettingDescriptor] = [
        .init(value: .group(footer: "Experimental. May conflict with local database writes.", items: [
            .init(key: "General.icloudSync", title: "iCloud Sync (Experimental)", value: .toggle()),
        ])),
    ]

    public static let advanced: [SettingDescriptor] = [
        .init(value: .group(footer: nil, items: [
            .init(key: "Advanced.clearNetworkCache", title: "Clear Network Cache", value: .button()),
            .init(key: "Advanced.clearImageCache", title: "Clear Image Cache", value: .button()),
            .init(key: "Advanced.resetSettings", title: "Reset Settings", value: .button(destructive: true)),
            .init(title: "Migrate Sources", value: .custom(id: "migrate")),
        ])),
    ]

    public static let download: [SettingDescriptor] = [
        .init(value: .group(footer: nil, items: [
            .init(key: "Downloads.onlyOnWifi", title: "Download Only on Wi-Fi", value: .toggle()),
            .init(
                key: "Downloads.concurrent",
                title: "Concurrent Downloads",
                value: .stepper(min: 1, max: 5, step: 1)
            ),
        ])),
    ]

    public static func items(for page: SettingPageID) -> [SettingDescriptor] {
        switch page {
        case .appearance: appearance
        case .library: library
        case .reader: reader
        case .icloud: icloud
        case .advanced: advanced
        case .downloads: download
        default: []
        }
    }
}
