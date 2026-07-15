//
//  AppleCoreMLEngine.swift
//  AidokuUpscale
//
//  CoreML-backed UpscaleEngine. Available only when CoreML can be imported.
//  Construction does not require a model on disk — processing fails gracefully
//  (or no-ops) until ModelManager has an enabled model.
//

import Foundation

#if canImport(CoreML)

/// Upscale engine that routes `PixelImage`s through the enabled CoreML model.
///
/// Models are resolved via `ModelManager` at process time, so the engine can be
/// created during app bootstrap before any packages are downloaded.
public struct AppleCoreMLEngine: UpscaleEngine {
    private let modelManager: ModelManager
    /// When true and no model is enabled, returns the input unchanged.
    private let passthroughWhenDisabled: Bool
    /// Optional max source height (mirrors `Reader.upscaleMaxHeight` behaviour).
    private let maxSourceHeight: Int?

    public init(
        modelManager: ModelManager,
        passthroughWhenDisabled: Bool = true,
        maxSourceHeight: Int? = nil
    ) {
        self.modelManager = modelManager
        self.passthroughWhenDisabled = passthroughWhenDisabled
        self.maxSourceHeight = maxSourceHeight
    }

    public func process(_ image: PixelImage) async throws -> PixelImage {
        if let maxSourceHeight, image.height >= maxSourceHeight {
            return image
        }

        let model: (any ImageProcessingModel)?
        do {
            model = try await modelManager.enabledProcessingModel()
        } catch {
            if passthroughWhenDisabled {
                return image
            }
            throw UpscaleError.modelLoadFailed(error.localizedDescription)
        }

        guard let model else {
            if passthroughWhenDisabled {
                return image
            }
            throw UpscaleError.modelNotFound("No upscaling model enabled")
        }

        do {
            return try await model.process(image)
        } catch {
            throw UpscaleError.processingFailed(error.localizedDescription)
        }
    }
}

#else

/// Stub type so call sites can reference `AppleCoreMLEngine` behind availability checks.
///
/// On non-Apple platforms this is never constructible as an engine — use
/// `NullUpscaleEngine` instead. The type exists only for conditional compilation
/// ergonomics in higher layers.
public enum AppleCoreMLEngineUnavailable {
    public static var isAvailable: Bool { false }
}

#endif

/// Factory that prefers CoreML when present, otherwise Null.
public enum UpscaleEngineFactory {
    /// Build the best available engine for the host.
    ///
    /// - Parameter modelManager: Required on CoreML hosts; ignored for Null.
    public static func makeDefault(
        modelManager: ModelManager? = nil,
        maxSourceHeight: Int? = nil
    ) -> any UpscaleEngine {
#if canImport(CoreML)
        if let modelManager {
            return AppleCoreMLEngine(
                modelManager: modelManager,
                passthroughWhenDisabled: true,
                maxSourceHeight: maxSourceHeight
            )
        }
#endif
        return NullUpscaleEngine()
    }
}
