//
//  SettingRowView.swift
//  AidokuAppUI
//

import SwiftCrossUI

/// Renders a single SettingDescriptor against a SettingStore.
public struct SettingRowView: View {
    public var setting: SettingDescriptor
    public var store: SettingStore
    public var path: Binding<NavigationPath>
    public var onButton: (@MainActor @Sendable (SettingDescriptor) -> Void)?

    @Environment(\.aidokuTheme) private var theme

    public init(
        setting: SettingDescriptor,
        store: SettingStore,
        path: Binding<NavigationPath>,
        onButton: (@MainActor @Sendable (SettingDescriptor) -> Void)? = nil
    ) {
        self.setting = setting
        self.store = store
        self.path = path
        self.onButton = onButton
    }

    public var body: some View {
        if store.isVisible(setting) {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch setting.value {
        case .group(let footer, let items):
            VStack(alignment: .leading, spacing: 0) {
                if !setting.title.isEmpty {
                    Text(setting.title.uppercased())
                        .font(theme.captionFont)
                        .foregroundColor(theme.secondaryLabel)
                        .padding(.horizontal, theme.contentPadding)
                        .padding(.top, 12)
                        .padding(.bottom, 6)
                }
                ForEach(items, id: \.id) { item in
                    VStack(spacing: 0) {
                        SettingRowView(setting: item, store: store, path: path, onButton: onButton)
                        Divider()
                    }
                }
                if let footer, !footer.isEmpty {
                    Text(footer)
                        .font(theme.captionFont)
                        .foregroundColor(theme.secondaryLabel)
                        .padding(.horizontal, theme.contentPadding)
                        .padding(.vertical, 8)
                }
            }

        case .toggle(let subtitle):
            let key = setting.key
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(setting.title)
                    if let subtitle {
                        Text(subtitle)
                            .font(theme.captionFont)
                            .foregroundColor(theme.secondaryLabel)
                    }
                }
                Spacer(minLength: 8)
                Toggle("", isOn: Binding(
                    get: { store.bool(key) },
                    set: { store.setBool($0, forKey: key) }
                ))
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .select(let values, let titles):
            let key = setting.key
            VStack(alignment: .leading, spacing: 6) {
                Text(setting.title)
                let options = zip(values, titles).map { "\($0.1)" }
                let selection = Binding<String?>(
                    get: {
                        let current = store.string(key)
                        if let idx = values.firstIndex(of: current) {
                            return titles[idx]
                        }
                        return titles.first
                    },
                    set: { newTitle in
                        guard let newTitle, let idx = titles.firstIndex(of: newTitle) else { return }
                        store.setString(values[idx], forKey: key)
                    }
                )
                Picker(of: options, selection: selection)
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .multiselect(let values, let titles):
            let key = setting.key
            VStack(alignment: .leading, spacing: 6) {
                Text(setting.title)
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    multiselectRow(
                        key: key,
                        value: value,
                        title: titles.indices.contains(index) ? titles[index] : value
                    )
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .segment(let options):
            let key = setting.key
            VStack(alignment: .leading, spacing: 6) {
                Text(setting.title)
                let selection = Binding<String?>(
                    get: {
                        let raw = store.string(key)
                        let idx = Int(raw.isEmpty ? "0" : raw) ?? 0
                        return options.indices.contains(idx) ? options[idx] : options.first
                    },
                    set: { newValue in
                        guard let newValue, let idx = options.firstIndex(of: newValue) else { return }
                        store.setString(String(idx), forKey: key)
                    }
                )
                Picker(of: options, selection: selection)
                    .pickerStyle(.segmented)
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .text(let placeholder, let secure):
            let key = setting.key
            VStack(alignment: .leading, spacing: 4) {
                Text(setting.title)
                if secure {
                    SecureField(placeholder, text: Binding(
                        get: { store.string(key) },
                        set: { store.setString($0, forKey: key) }
                    ))
                } else {
                    TextField(placeholder, text: Binding(
                        get: { store.string(key) },
                        set: { store.setString($0, forKey: key) }
                    ))
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .stepper(let minimum, let maximum, let step):
            let key = setting.key
            HStack {
                Text(setting.title)
                Spacer(minLength: 8)
                Text(String(format: "%.0f", store.double(key)))
                    .foregroundColor(theme.secondaryLabel)
                Button("−") {
                    store.setDouble(Swift.max(minimum, store.double(key) - step), forKey: key)
                }
                Button("+") {
                    store.setDouble(Swift.min(maximum, store.double(key) + step), forKey: key)
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .page(let page, _):
            NavigationLink(setting.title, value: Route.settingsPage(page), path: path)
                .padding(.horizontal, theme.contentPadding)
                .padding(.vertical, theme.rowVerticalPadding)

        case .button(let destructive):
            Button(setting.title) {
                onButton?(setting)
            }
            .foregroundColor(destructive ? theme.danger : theme.accent)
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)

        case .custom(let id):
            if id == "migrate" {
                NavigationLink(setting.title, value: Route.migrateSources, path: path)
                    .padding(.horizontal, theme.contentPadding)
                    .padding(.vertical, theme.rowVerticalPadding)
            } else {
                HStack {
                    Text(setting.title)
                    Spacer(minLength: 0)
                    Text(id)
                        .font(theme.captionFont)
                        .foregroundColor(theme.secondaryLabel)
                }
                .padding(.horizontal, theme.contentPadding)
                .padding(.vertical, theme.rowVerticalPadding)
            }

        case .info:
            VStack(alignment: .leading, spacing: 4) {
                Text(setting.title)
                    .font(theme.headlineFont)
                if let subtitle = setting.subtitle {
                    Text(subtitle)
                        .font(theme.captionFont)
                        .foregroundColor(theme.secondaryLabel)
                }
            }
            .padding(.horizontal, theme.contentPadding)
            .padding(.vertical, theme.rowVerticalPadding)
        }
    }

    private func multiselectRow(key: String, value: String, title: String) -> some View {
        let selected = store.stringArray(key).contains(value)
        return Button((selected ? "✓ " : "○ ") + title) {
            var current = store.stringArray(key)
            if selected {
                current.removeAll { $0 == value }
            } else {
                current.append(value)
            }
            store.setStringArray(current, forKey: key)
        }
    }
}

public struct SettingListView: View {
    public var settings: [SettingDescriptor]
    public var store: SettingStore
    public var path: Binding<NavigationPath>
    public var onButton: (@MainActor @Sendable (SettingDescriptor) -> Void)?

    public init(
        settings: [SettingDescriptor],
        store: SettingStore,
        path: Binding<NavigationPath>,
        onButton: (@MainActor @Sendable (SettingDescriptor) -> Void)? = nil
    ) {
        self.settings = settings
        self.store = store
        self.path = path
        self.onButton = onButton
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Touch store.revision so UI refreshes on setting changes.
                let _ = store.revision
                ForEach(settings, id: \.id) { setting in
                    SettingRowView(
                        setting: setting,
                        store: store,
                        path: path,
                        onButton: onButton
                    )
                }
            }
        }
    }
}
