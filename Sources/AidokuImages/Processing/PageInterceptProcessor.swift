//
//  PageInterceptProcessor.swift
//  AidokuImages
//
//  Protocol hook replacing Nuke PageInterceptorProcessor (no AidokuRunner dep).
//

import Foundation

/// External handler that rewrites page image data (Wasm / source page processors).
public protocol PageInterceptHandler: Sendable {
    /// Process a fetched page. Return replacement image bytes (still encoded) or RGBA via `ImageData`.
    func processPage(
        data: Data?,
        image: ImageData?,
        context: ImageProcessingContext
    ) async throws -> PageInterceptResult
}

public enum PageInterceptResult: Sendable {
    case image(ImageData)
    case data(Data)
    /// Keep the already-decoded image (no-op).
    case unchanged
}

/// Processor that delegates to a `PageInterceptHandler`.
public struct PageInterceptProcessor: ContextAwareImageProcessor {
    public let identifier: String
    public let handler: any PageInterceptHandler

    public init(
        handler: any PageInterceptHandler,
        identifier: String = "com.github.Aidoku/AidokuImages/pageProcessor"
    ) {
        self.handler = handler
        self.identifier = identifier
    }

    public func process(_ image: ImageData, context: ImageProcessingContext) async throws -> ImageData {
        let result = try await handler.processPage(
            data: context.originalData,
            image: image,
            context: context
        )
        switch result {
        case .unchanged:
            return image
        case .image(let imageData):
            return imageData
        case .data(let data):
            return try ImageDecoder.decode(data)
        }
    }
}
