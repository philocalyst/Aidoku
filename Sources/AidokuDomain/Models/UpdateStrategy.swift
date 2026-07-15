//
//  UpdateStrategy.swift
//  AidokuDomain
//

/// Whether library metadata/chapter refresh should run for a series.
public enum UpdateStrategy: Int, Codable, Sendable, CaseIterable, Hashable {
    case always = 0
    case never = 1

    public var stringValue: String {
        switch self {
        case .always: "always"
        case .never: "never"
        }
    }
}
