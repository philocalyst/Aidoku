//
//  AppleOAuthSession.swift
//  AidokuPlatform
//
//  ASWebAuthenticationSession when AuthenticationServices is available.
//

import Foundation

#if canImport(AuthenticationServices)
import AuthenticationServices

#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// OAuth via `ASWebAuthenticationSession` (iOS / macOS).
@MainActor
public final class AppleOAuthSession: NSObject, OAuthSessionService, ASWebAuthenticationPresentationContextProviding, @unchecked Sendable {
    public var prefersEphemeralSession: Bool
    private var session: ASWebAuthenticationSession?
    private var continuation: CheckedContinuation<URL, Error>?

    public init(prefersEphemeralSession: Bool = false) {
        self.prefersEphemeralSession = prefersEphemeralSession
    }

    public func start(url: URL, callbackScheme: String) async throws -> URL {
        // Cancel in-flight session.
        session?.cancel()
        session = nil
        if let continuation {
            continuation.resume(throwing: PlatformError.cancelled)
            self.continuation = nil
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let session = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: callbackScheme
            ) { [weak self] callbackURL, error in
                guard let self else { return }
                Task { @MainActor in
                    self.session = nil
                    if let error {
                        if let authError = error as? ASWebAuthenticationSessionError,
                           authError.code == .canceledLogin {
                            self.finish(.failure(PlatformError.cancelled))
                        } else {
                            self.finish(.failure(PlatformError.oauth(error.localizedDescription)))
                        }
                        return
                    }
                    if let callbackURL {
                        self.finish(.success(callbackURL))
                    } else {
                        self.finish(.failure(PlatformError.oauth("Missing callback URL")))
                    }
                }
            }
            session.prefersEphemeralWebBrowserSession = prefersEphemeralSession
            session.presentationContextProvider = self
            self.session = session
            if !session.start() {
                self.session = nil
                self.finish(.failure(PlatformError.oauth("ASWebAuthenticationSession failed to start")))
            }
        }
    }

    public func cancel() async {
        session?.cancel()
        session = nil
        finish(.failure(PlatformError.cancelled))
    }

    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
#if canImport(UIKit) && !os(watchOS)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.flatMap(\.windows).first {
            return window
        }
        return ASPresentationAnchor()
#elseif canImport(AppKit)
        return NSApplication.shared.keyWindow
            ?? NSApplication.shared.windows.first
            ?? ASPresentationAnchor()
#else
        return ASPresentationAnchor()
#endif
    }

    private func finish(_ result: Result<URL, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(with: result)
    }
}

#else

/// Stub when AuthenticationServices is unavailable.
public actor AppleOAuthSession: OAuthSessionService {
    public init(prefersEphemeralSession: Bool = false) {}

    public func start(url: URL, callbackScheme: String) async throws -> URL {
        throw PlatformError.unsupported("AuthenticationServices unavailable")
    }

    public func cancel() async {}
}

#endif

public enum OAuthSessionServiceFactory {
    @MainActor
    public static func live(openURL: any OpenURLService) -> any OAuthSessionService {
#if canImport(AuthenticationServices) && (os(iOS) || os(macOS) || os(visionOS))
        return AppleOAuthSession()
#else
        return CallbackOAuthSession(openURL: openURL)
#endif
    }

    public static func null() -> any OAuthSessionService {
        NullOAuthSession()
    }
}
