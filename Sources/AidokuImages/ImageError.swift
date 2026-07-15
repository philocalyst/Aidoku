//
//  ImageError.swift
//  AidokuImages
//

import Foundation

public enum ImageError: Error, Sendable, Equatable {
    case invalidSource
    case emptyData
    case decodeFailed(String)
    case unsupportedFormat(String)
    case network(String)
    case processingFailed(String)
    case cancelled
    case cacheIO(String)
}
