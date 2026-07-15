//
//  OAuthLogin.swift
//  AidokuTracking
//

import Foundation

public enum OAuthLoginError: Error, Sendable {
    case missingAuthenticationURL
    case session(OAuthSessionError)
    case other(String)
}

extension OAuthTracker {
    /// Present the tracker's auth URL via an injected `OAuthSession` and handle the callback.
    public func login(using session: any OAuthSession, callbackScheme: String = "aidoku") async throws {
        guard let url = await getAuthenticationUrl() else {
            throw OAuthLoginError.missingAuthenticationURL
        }
        do {
            let callback = try await session.authenticate(url: url, callbackScheme: callbackScheme)
            await handleAuthenticationCallback(url: callback)
        } catch let error as OAuthSessionError {
            throw OAuthLoginError.session(error)
        } catch {
            throw OAuthLoginError.other(String(describing: error))
        }
    }
}
