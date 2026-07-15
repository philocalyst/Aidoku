//
//  AppleChallengeWebView.swift
//  AidokuPlatform
//
//  WKWebView-backed challenge host (Apple platforms only).
//

import Foundation

#if canImport(WebKit)
import WebKit

#if canImport(UIKit)
import UIKit
#endif
#if canImport(AppKit)
import AppKit
#endif

/// Off-screen (or optionally visible) `WKWebView` challenge runner for Cloudflare-style gates.
@MainActor
public final class AppleChallengeWebView: NSObject, ChallengeWebViewHosting, WKNavigationDelegate, @unchecked Sendable {
    private var webView: WKWebView?
    private var continuation: CheckedContinuation<ChallengeWebViewResult, Error>?
    private var isComplete: (@Sendable (URL) -> Bool)?
    private var timeoutTask: Task<Void, Never>?
    private var userAgent: String?

#if canImport(UIKit) && !os(watchOS)
    public weak var presenter: UIViewController?
    private var hostedController: UIViewController?
#endif

    /// When true, attaches the web view to a visible controller if `presenter` is set.
    public var showsUI: Bool

    public init(showsUI: Bool = false) {
        self.showsUI = showsUI
    }

    public func presentChallenge(
        request: ChallengeWebViewRequest,
        isComplete: @escaping @Sendable (URL) -> Bool
    ) async throws -> ChallengeWebViewResult {
        await dismiss()

        self.isComplete = isComplete
        self.userAgent = request.userAgent

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        if let userAgent = request.userAgent {
            webView.customUserAgent = userAgent
        }
        self.webView = webView

#if canImport(UIKit) && !os(watchOS)
        if showsUI, let presenter {
            let controller = UIViewController()
            controller.view.backgroundColor = .systemBackground
            webView.translatesAutoresizingMaskIntoConstraints = false
            controller.view.addSubview(webView)
            NSLayoutConstraint.activate([
                webView.topAnchor.constraint(equalTo: controller.view.topAnchor),
                webView.bottomAnchor.constraint(equalTo: controller.view.bottomAnchor),
                webView.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor),
                webView.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor)
            ])
            let nav = UINavigationController(rootViewController: controller)
            controller.navigationItem.rightBarButtonItem = UIBarButtonItem(
                barButtonSystemItem: .cancel,
                target: self,
                action: #selector(cancelTapped)
            )
            presenter.present(nav, animated: true)
            hostedController = nav
        }
#endif

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            webView.load(request.urlRequest)

            let timeout = request.timeout
            timeoutTask = Task { [weak self] in
                let ns = UInt64(timeout * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
                await self?.fail(.webView("Challenge WebView timed out"))
            }
        }
    }

    public func dismiss() async {
        timeoutTask?.cancel()
        timeoutTask = nil
#if canImport(UIKit) && !os(watchOS)
        hostedController?.dismiss(animated: true)
        hostedController = nil
#endif
        webView?.stopLoading()
        webView?.navigationDelegate = nil
        webView = nil
        isComplete = nil
        if let continuation {
            self.continuation = nil
            continuation.resume(throwing: PlatformError.cancelled)
        }
    }

    // MARK: - WKNavigationDelegate

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard let url = webView.url, let isComplete, isComplete(url) else { return }
        Task { await self.complete(from: webView, url: url) }
    }

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url, let isComplete, isComplete(url) {
            decisionHandler(.allow)
            Task { await self.complete(from: webView, url: url) }
            return
        }
        decisionHandler(.allow)
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        Task { await self.fail(.webView(error.localizedDescription)) }
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        Task { await self.fail(.webView(error.localizedDescription)) }
    }

    // MARK: - Private

    private func complete(from webView: WKWebView, url: URL) async {
        guard continuation != nil else { return }
        timeoutTask?.cancel()
        timeoutTask = nil

        let cookieStore = webView.configuration.websiteDataStore.httpCookieStore
        let cookies: [ChallengeCookie] = await withCheckedContinuation { cont in
            cookieStore.getAllCookies { httpCookies in
                cont.resume(returning: httpCookies.map(ChallengeCookie.init(httpCookie:)))
            }
        }

        let ua = userAgent ?? webView.value(forKey: "userAgent") as? String
        let result = ChallengeWebViewResult(
            finalURL: url,
            cookies: cookies,
            userAgent: ua
        )

#if canImport(UIKit) && !os(watchOS)
        hostedController?.dismiss(animated: true)
        hostedController = nil
#endif
        self.webView?.navigationDelegate = nil
        self.webView = nil
        self.isComplete = nil

        if let continuation {
            self.continuation = nil
            continuation.resume(returning: result)
        }
    }

    private func fail(_ error: PlatformError) async {
        guard let continuation else { return }
        timeoutTask?.cancel()
        timeoutTask = nil
#if canImport(UIKit) && !os(watchOS)
        hostedController?.dismiss(animated: true)
        hostedController = nil
#endif
        webView?.navigationDelegate = nil
        webView = nil
        isComplete = nil
        self.continuation = nil
        continuation.resume(throwing: error)
    }

#if canImport(UIKit) && !os(watchOS)
    @objc private func cancelTapped() {
        Task { await fail(.cancelled) }
    }
#endif
}

#else

/// Stub when WebKit is unavailable (Linux / Windows).
public actor AppleChallengeWebView: ChallengeWebViewHosting {
    public init(showsUI: Bool = false) {}

    public func presentChallenge(
        request: ChallengeWebViewRequest,
        isComplete: @escaping @Sendable (URL) -> Bool
    ) async throws -> ChallengeWebViewResult {
        throw PlatformError.unsupported("WKWebView / WebKit is only available on Apple platforms")
    }

    public func dismiss() async {}
}

#endif

public enum ChallengeWebViewFactory {
    @MainActor
    public static func live(showsUI: Bool = false) -> any ChallengeWebViewHosting {
#if canImport(WebKit)
        return AppleChallengeWebView(showsUI: showsUI)
#else
        return NullChallengeWebView(
            error: .unsupported("Challenge WebView requires WebKit")
        )
#endif
    }

    public static func null() -> any ChallengeWebViewHosting {
        NullChallengeWebView()
    }
}
