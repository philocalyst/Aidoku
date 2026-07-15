//
//  ImageProcessor.swift
//  AidokuImages
//

import Foundation

/// Async image processor. Identifier participates in cache keys.
public protocol ImageProcessor: Sendable {
    var identifier: String { get }
    func process(_ image: ImageData) async throws -> ImageData
}

/// Context passed to data-aware processors (page intercept, etc.).
public struct ImageProcessingContext: Sendable {
    public var request: ImageRequest
    public var originalData: Data?
    public var httpResponseStatusCode: Int?
    public var httpResponseHeaders: [String: String]

    public init(
        request: ImageRequest,
        originalData: Data? = nil,
        httpResponseStatusCode: Int? = nil,
        httpResponseHeaders: [String: String] = [:]
    ) {
        self.request = request
        self.originalData = originalData
        self.httpResponseStatusCode = httpResponseStatusCode
        self.httpResponseHeaders = httpResponseHeaders
    }
}

/// Processor that may need original bytes / HTTP metadata (page interceptor path).
public protocol ContextAwareImageProcessor: ImageProcessor {
    func process(_ image: ImageData, context: ImageProcessingContext) async throws -> ImageData
}

extension ContextAwareImageProcessor {
    public func process(_ image: ImageData) async throws -> ImageData {
        try await process(image, context: ImageProcessingContext(request: ImageRequest(data: Data())))
    }
}
