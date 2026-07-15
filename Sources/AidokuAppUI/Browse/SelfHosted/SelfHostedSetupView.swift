//
//  SelfHostedSetupView.swift
//  AidokuAppUI
//

import SwiftCrossUI

public struct ServerCheckResult: Hashable, Sendable {
    public var canSkipLogin: Bool
    public var canLoginBasic: Bool
    public var canLoginApiKey: Bool

    public init(canSkipLogin: Bool = false, canLoginBasic: Bool = true, canLoginApiKey: Bool = true) {
        self.canSkipLogin = canSkipLogin
        self.canLoginBasic = canLoginBasic
        self.canLoginApiKey = canLoginApiKey
    }
}

/// Shared form chrome for Komga / Kavita / Suwayomi / Local setup flows.
public struct SelfHostedSetupView: View {
    public var title: String
    public var info: String
    public var placeholderServer: String
    public var useEmail: Bool
    public var onCheck: @MainActor @Sendable (String) async -> ServerCheckResult
    public var onLogin: @MainActor @Sendable (String, String, String) async -> Bool

    @Binding public var path: NavigationPath

    @State private var name: String = ""
    @State private var server: String = ""
    @State private var username: String = ""
    @State private var password: String = ""
    @State private var apiKey: String = ""
    @State private var useAPIKey = false
    @State private var phase: Phase = .server
    @State private var check = ServerCheckResult()
    @State private var errorMessage: String?
    @State private var isWorking = false

    @Environment(\.aidokuTheme) private var theme

    private enum Phase {
        case server
        case login
        case done
    }

    public init(
        title: String,
        info: String,
        placeholderServer: String,
        useEmail: Bool = false,
        path: Binding<NavigationPath>,
        onCheck: @escaping @MainActor @Sendable (String) async -> ServerCheckResult = { _ in ServerCheckResult() },
        onLogin: @escaping @MainActor @Sendable (String, String, String) async -> Bool = { _, _, _ in true }
    ) {
        self.title = title
        self.info = info
        self.placeholderServer = placeholderServer
        self.useEmail = useEmail
        self._path = path
        self.onCheck = onCheck
        self.onLogin = onLogin
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(title)
                    .font(.title)
                    .foregroundColor(theme.accent)
                Text(info)
                    .foregroundColor(theme.secondaryLabel)

                TextField("Display name", text: $name)
                TextField(placeholderServer, text: $server)

                if phase == .login {
                    if check.canLoginApiKey {
                        Toggle("Use API key", isOn: $useAPIKey)
                    }
                    if useAPIKey {
                        SecureField("API key", text: $apiKey)
                    } else if check.canLoginBasic {
                        TextField(useEmail ? "Email" : "Username", text: $username)
                        SecureField("Password", text: $password)
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundColor(theme.danger)
                }

                if phase == .done {
                    Text("Source configured.")
                        .foregroundColor(theme.success)
                    Button("Done") {
                        path.removeLast()
                    }
                } else {
                    Button(isWorking ? "Working…" : primaryLabel) {
                        Task { await advance() }
                    }
                    .disabled(isWorking || server.isEmpty)
                }

                Spacer(minLength: 0)
            }
            .padding(theme.contentPadding)
        }
    }

    private var primaryLabel: String {
        switch phase {
        case .server: "Continue"
        case .login: "Log In"
        case .done: "Done"
        }
    }

    private func advance() async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        switch phase {
        case .server:
            check = await onCheck(server)
            if check.canSkipLogin && !check.canLoginBasic && !check.canLoginApiKey {
                let ok = await onLogin(name.isEmpty ? title : name, server, "")
                phase = ok ? .done : .server
                if !ok { errorMessage = "Could not connect." }
            } else {
                phase = .login
            }
        case .login:
            let secret = useAPIKey ? apiKey : password
            let user = useAPIKey ? "" : username
            let ok = await onLogin(name.isEmpty ? title : name, server, useAPIKey ? secret : "\(user):\(secret)")
            if ok {
                phase = .done
            } else {
                errorMessage = "Login failed."
            }
        case .done:
            break
        }
    }
}

public struct KomgaSetupView: View {
    @Binding public var path: NavigationPath
    public init(path: Binding<NavigationPath>) { self._path = path }
    public var body: some View {
        SelfHostedSetupView(
            title: "Komga",
            info: "Connect to a Komga server to browse your libraries.",
            placeholderServer: "https://komga.example.com",
            path: $path
        )
    }
}

public struct KavitaSetupView: View {
    @Binding public var path: NavigationPath
    public init(path: Binding<NavigationPath>) { self._path = path }
    public var body: some View {
        SelfHostedSetupView(
            title: "Kavita",
            info: "Connect to a Kavita server. API key login is preferred.",
            placeholderServer: "https://kavita.example.com",
            path: $path
        )
    }
}

public struct SuwayomiSetupView: View {
    @Binding public var path: NavigationPath
    public init(path: Binding<NavigationPath>) { self._path = path }
    public var body: some View {
        SelfHostedSetupView(
            title: "Suwayomi",
            info: "Connect to a Suwayomi / Tachidesk server.",
            placeholderServer: "http://127.0.0.1:4567",
            path: $path
        )
    }
}

public struct LocalSetupView: View {
    @Binding public var path: NavigationPath
    @Environment(\.aidokuTheme) private var theme

    public init(path: Binding<NavigationPath>) { self._path = path }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Local Files")
                .font(.title)
                .foregroundColor(theme.accent)
            Text("Import CBZ/CBR/PDF folders from disk. File pickers are provided by the platform backend.")
                .foregroundColor(theme.secondaryLabel)
            Button("Choose Folder…") {
                // Platform file dialog is available via Environment when wired.
            }
            Button("Done") {
                path.removeLast()
            }
            Spacer(minLength: 0)
        }
        .padding(theme.contentPadding)
    }
}
