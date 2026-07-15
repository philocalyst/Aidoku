//
//  AidokuError.swift
//  AidokuDomain
//

public enum AidokuError: Error, Sendable, Hashable {
    case notFound
    case cancelled
    case invalidData(String)
    case io(String)
    case network(String)
    case source(String)
    case persistence(String)
    case unauthorized
    case unsupported(String)
}
