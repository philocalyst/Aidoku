//
//  AidokuPlatformExports.swift
//  AidokuPlatform
//
//  Module root — depends on AidokuDomain per monorepo graph (PackageLayout).
//

import AidokuDomain

/// Module identity / version metadata for diagnostics.
public enum AidokuPlatformModule: Sendable {
    public static let name = "AidokuPlatform"
    public static let bundleIdentifierDefault = "xyz.skitty.Aidoku"

    /// Maps a platform failure into the domain error surface when crossing layers.
    public static func mapError(_ error: PlatformError) -> AidokuError {
        switch error {
        case .cancelled:
            return .cancelled
        case .authorizationDenied, .authenticationFailed, .invalidPIN:
            return .unauthorized
        case .unsupported(let detail), .unavailable(let detail):
            return .unsupported(detail)
        case .io(let detail), .secureStore(let detail):
            return .io(detail)
        case .notFound(let detail):
            return .notFound
        case .oauth(let detail), .webView(let detail):
            return .network(detail)
        }
    }
}
