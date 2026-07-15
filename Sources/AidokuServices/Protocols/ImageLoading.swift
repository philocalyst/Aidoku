//
//  ImageLoading.swift
//  AidokuServices
//

import Foundation

/// Async image / page byte loading (covers, reader pages, etc.).
public protocol ImageLoading: Sendable {
    func loadImage(from url: URL) async throws -> LoadedImage
    func loadData(from url: URL) async throws -> Data
}

public extension ImageLoading {
    func loadData(from url: URL) async throws -> Data {
        try await loadImage(from: url).data
    }
}
