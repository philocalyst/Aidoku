//
//  OAuthResponse.swift
//  AidokuTracking
//

import Foundation

public struct OAuthResponse: Codable, Sendable, Equatable {
    public var tokenType: String?
    public var refreshToken: String?
    public var accessToken: String?
    public var expiresIn: Int?
    public var createdAt: Date
    /// Whether we've already alerted the user that re-login is needed.
    public var askedForRefresh: Bool

    public init(
        tokenType: String? = nil,
        refreshToken: String? = nil,
        accessToken: String? = nil,
        expiresIn: Int? = nil,
        createdAt: Date = Date(),
        askedForRefresh: Bool = false
    ) {
        self.tokenType = tokenType
        self.refreshToken = refreshToken
        self.accessToken = accessToken
        self.expiresIn = expiresIn
        self.createdAt = createdAt
        self.askedForRefresh = askedForRefresh
    }

    public var expired: Bool {
        Date() > createdAt + TimeInterval(expiresIn ?? 0)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tokenType = try container.decodeIfPresent(String.self, forKey: .tokenType)
        refreshToken = try container.decodeIfPresent(String.self, forKey: .refreshToken)
        accessToken = try container.decodeIfPresent(String.self, forKey: .accessToken)
        expiresIn = try container.decodeIfPresent(Int.self, forKey: .expiresIn)
        askedForRefresh = try container.decodeIfPresent(Bool.self, forKey: .askedForRefresh) ?? false
        createdAt = Date()
    }

    public enum CodingKeys: String, CodingKey {
        case tokenType = "token_type"
        case refreshToken = "refresh_token"
        case accessToken = "access_token"
        case expiresIn = "expires_in"
        case askedForRefresh = "asked_for_refresh"
    }
}
