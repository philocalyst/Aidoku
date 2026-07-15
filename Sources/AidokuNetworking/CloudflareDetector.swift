//
//  CloudflareDetector.swift
//  AidokuNetworking
//

import Foundation
@preconcurrency import SwiftSoup

/// Heuristic detector for Cloudflare challenge / block pages.
///
/// Ported from legacy `CloudflareHandler.shouldHandle` — status codes, `Server`
/// header, and known challenge DOM ids — without any WebKit dependency.
public struct CloudflareDetector: Sendable, Equatable {
    public static let shared = CloudflareDetector()

    public static let blockedStatusCodes: Set<Int> = [403, 503]

    public static let cloudflareServers: Set<String> = [
        "cloudflare",
        "cloudflare-nginx",
    ]

    /// DOM element ids that indicate an unresolved CF challenge page.
    public static let challengeElementIds: [String] = [
        "challenge-error-title",
        "challenge-error-text",
    ]

    public init() {}

    /// Detect a Cloudflare challenge from discrete response parts.
    public func isChallenge(
        statusCode: Int,
        headers: [String: String],
        body: Data
    ) -> Bool {
        guard Self.blockedStatusCodes.contains(statusCode) else { return false }
        guard isCloudflareServer(headers: headers) else { return false }
        return hasChallengeMarkup(in: body)
    }

    /// Detect a Cloudflare challenge from a `NetworkResponse`.
    public func isChallenge(_ response: NetworkResponse) -> Bool {
        isChallenge(
            statusCode: response.statusCode,
            headers: response.headers,
            body: response.data
        )
    }

    /// Detect from Foundation types (legacy call-site bridge).
    public func isChallenge(response: HTTPURLResponse, data: Data) -> Bool {
        var headers: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            if let key = key as? String {
                headers[key] = String(describing: value)
            }
        }
        return isChallenge(statusCode: response.statusCode, headers: headers, body: data)
    }

    /// Whether the `Server` header identifies Cloudflare.
    public func isCloudflareServer(headers: [String: String]) -> Bool {
        guard let server = headerValue("Server", in: headers)?.lowercased() else {
            return false
        }
        return Self.cloudflareServers.contains(server)
    }

    /// Whether HTML body contains known Cloudflare challenge markers.
    public func hasChallengeMarkup(in data: Data) -> Bool {
        guard let html = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .ascii)
        else {
            return false
        }
        return hasChallengeMarkup(in: html)
    }

    public func hasChallengeMarkup(in html: String) -> Bool {
        // Fast path: substring check before full parse.
        let lowered = html.lowercased()
        let mentionsChallenge = Self.challengeElementIds.contains { lowered.contains($0) }
            || lowered.contains("cf-turnstile")
            || lowered.contains("cf-browser-verification")
            || lowered.contains("just a moment")
        guard mentionsChallenge else { return false }

        do {
            let doc = try SwiftSoup.parse(html)
            for id in Self.challengeElementIds {
                if try doc.getElementById(id) != nil {
                    return true
                }
            }
            // Turnstile widget / managed challenge form.
            if try doc.select("input[name=cf-turnstile-response]").first() != nil {
                return true
            }
            if try doc.select("#cf-challenge-running, .cf-browser-verification, #challenge-form").first() != nil {
                return true
            }
            // Managed interstitial ("Just a moment…") without the error-title nodes.
            if lowered.contains("just a moment")
                || lowered.contains("cf-turnstile")
                || lowered.contains("cf-browser-verification")
            {
                return true
            }
        } catch {
            // If parse fails but fast-path markers matched, treat as challenge.
            return true
        }
        return false
    }

    private func headerValue(_ name: String, in headers: [String: String]) -> String? {
        if let direct = headers[name] { return direct }
        let lower = name.lowercased()
        return headers.first { $0.key.lowercased() == lower }?.value
    }
}
