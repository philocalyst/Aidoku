//
//  PlatformServices.swift
//  AidokuPlatform
//
//  Composition root for platform adapters (null + live factories).
//

import Foundation

/// Bundle of platform adapters injected into services / UI.
public struct PlatformServices: Sendable {
    public var paths: AppPaths
    public var filePicker: any FilePickingService
    public var notifications: any NotificationService
    public var appLock: any AppLockService
    public var backgroundRefresh: any BackgroundRefreshService
    public var openURL: any OpenURLService
    public var revealFile: any RevealFileService
    public var secureStore: any SecureStore
    public var oauth: any OAuthSessionService
    public var challengeWebView: any ChallengeWebViewHosting

    public init(
        paths: AppPaths,
        filePicker: any FilePickingService,
        notifications: any NotificationService,
        appLock: any AppLockService,
        backgroundRefresh: any BackgroundRefreshService,
        openURL: any OpenURLService,
        revealFile: any RevealFileService,
        secureStore: any SecureStore,
        oauth: any OAuthSessionService,
        challengeWebView: any ChallengeWebViewHosting
    ) {
        self.paths = paths
        self.filePicker = filePicker
        self.notifications = notifications
        self.appLock = appLock
        self.backgroundRefresh = backgroundRefresh
        self.openURL = openURL
        self.revealFile = revealFile
        self.secureStore = secureStore
        self.oauth = oauth
        self.challengeWebView = challengeWebView
    }

    /// Fully null / in-memory stack for unit tests and headless tooling.
    public static func null(bundleIdentifier: String = "xyz.skitty.Aidoku.null") -> PlatformServices {
        let paths = AppPaths.default(bundleIdentifier: bundleIdentifier)
        let store = NullSecureStore()
        return PlatformServices(
            paths: paths,
            filePicker: NullFilePicker(),
            notifications: NullNotificationService(),
            appLock: NullAppLockService(),
            backgroundRefresh: NullBackgroundRefreshService(),
            openURL: NullOpenURLService(),
            revealFile: NullRevealFileService(),
            secureStore: store,
            oauth: NullOAuthSession(),
            challengeWebView: NullChallengeWebView()
        )
    }

    /// Live adapters for the current compilation platform.
    ///
    /// - Note: Call from the main actor when UI-bound services (file picker, OAuth, WebView) are required.
    @MainActor
    public static func live(bundleIdentifier: String = "xyz.skitty.Aidoku") -> PlatformServices {
        let paths = AppPaths.default(bundleIdentifier: bundleIdentifier)
        let secureStore = Self.makeSecureStore(paths: paths)
        let openURL = OpenURLServiceFactory.live()
        let revealFile = RevealFileServiceFactory.live()
        let oauth = OAuthSessionServiceFactory.live(openURL: openURL)
        let challenge = ChallengeWebViewFactory.live()
        let filePicker = Self.makeFilePicker()
        let notifications = Self.makeNotifications()
        let appLock = AppLockServiceFactory.live(secureStore: secureStore)
        let background = BackgroundRefreshServiceFactory.live()

        return PlatformServices(
            paths: paths,
            filePicker: filePicker,
            notifications: notifications,
            appLock: appLock,
            backgroundRefresh: background,
            openURL: openURL,
            revealFile: revealFile,
            secureStore: secureStore,
            oauth: oauth,
            challengeWebView: challenge
        )
    }

    // MARK: - Factories

    public static func makeSecureStore(paths: AppPaths) -> any SecureStore {
#if canImport(Security) && (os(iOS) || os(macOS) || os(tvOS) || os(watchOS) || os(visionOS))
        return KeychainSecureStore(service: paths.bundleIdentifier)
#else
        return FileEncryptedSecureStore(paths: paths)
#endif
    }

    @MainActor
    public static func makeFilePicker() -> any FilePickingService {
#if os(macOS) || os(iOS) || os(visionOS)
        return AppleFilePicker()
#elseif os(Linux)
        return LinuxFilePicker()
#elseif os(Windows)
        return WindowsFilePicker()
#else
        return NullFilePicker()
#endif
    }

    public static func makeNotifications() -> any NotificationService {
#if canImport(UserNotifications) && (os(iOS) || os(macOS) || os(tvOS) || os(watchOS) || os(visionOS))
        return AppleNotificationService()
#elseif os(Linux)
        return LinuxNotificationService()
#elseif os(Windows)
        return WindowsNotificationService()
#else
        return NullNotificationService()
#endif
    }
}
