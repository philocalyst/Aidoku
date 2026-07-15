//
//  CustomSourceConfig.swift
//  AidokuSources
//
//  Sources-specific helpers for AidokuDomain.CustomSourceConfig.
//

import AidokuDomain
import Foundation

/// Install-kind used by `SourceService.createCustomSource` (excludes `.demo`).
public enum CustomSourceKind: String, Codable, Sendable, Hashable {
    case local
    case komga
    case kavita
    case suwayomi
}

extension CustomSourceConfig {
    /// Maps domain config to the install-kind used by SourceService factories.
    public var customSourceKind: CustomSourceKind? {
        switch self {
        case .demo: nil
        case .local: .local
        case .komga: .komga
        case .kavita: .kavita
        case .suwayomi: .suwayomi
        }
    }

    /// Preferred source key for this config when one is inherent.
    public var key: String? {
        switch self {
        case .demo: nil
        case .local: LocalSourceRunner.sourceKey
        case let .komga(c), let .kavita(c), let .suwayomi(c): c.key
        }
    }
}
