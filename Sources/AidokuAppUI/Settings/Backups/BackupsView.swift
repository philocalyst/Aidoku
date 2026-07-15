//
//  BackupsView.swift
//  AidokuAppUI
//

import Foundation
import SwiftCrossUI

public struct BackupsView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var backups: [BackupSummary] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Backups")
                    .font(.title)
                Spacer(minLength: 8)
                NavigationLink("Create", value: Route.backupCreate, path: $path)
            }
            .padding(theme.contentPadding)

            if isLoading && backups.isEmpty {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let errorMessage {
                ErrorView(message: errorMessage) { await load() }
            } else if backups.isEmpty {
                EmptyStateView(
                    title: "No Backups",
                    systemSymbol: "⇪",
                    description: "Create a backup to protect your library."
                )
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(backups, id: \.id) { backup in
                            VStack(spacing: 0) {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(backup.name)
                                        Text(Self.formatter.string(from: backup.date) + " · \(byteString(backup.sizeBytes))")
                                            .font(theme.captionFont)
                                            .foregroundColor(theme.secondaryLabel)
                                    }
                                    Spacer(minLength: 0)
                                    Button("Restore") {
                                        Task { try? await services.backups.restore(backup.id) }
                                    }
                                    Button("Delete") {
                                        Task {
                                            try? await services.backups.delete(backup.id)
                                            await load()
                                        }
                                    }
                                }
                                .padding(.horizontal, theme.contentPadding)
                                .padding(.vertical, 10)
                                Divider()
                            }
                        }
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            backups = try await services.backups.listBackups()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func byteString(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()
}

public struct BackupCreateView: View {
    public var services: AppServices
    @Binding public var path: NavigationPath

    @State private var name = "Aidoku Backup"
    @State private var isWorking = false
    @State private var errorMessage: String?

    @Environment(\.aidokuTheme) private var theme

    public init(services: AppServices, path: Binding<NavigationPath>) {
        self.services = services
        self._path = path
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Create Backup")
                .font(.title)
            TextField("Name", text: $name)
            if let errorMessage {
                Text(errorMessage).foregroundColor(theme.danger)
            }
            Button(isWorking ? "Creating…" : "Create") {
                Task {
                    isWorking = true
                    defer { isWorking = false }
                    do {
                        _ = try await services.backups.createBackup(name: name)
                        path.removeLast()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
            }
            .disabled(isWorking || name.isEmpty)
            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
    }
}
