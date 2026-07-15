//
//  ModelManager.swift
//  AidokuUpscale
//
//  Actor for listing / downloading / enabling CoreML upscale models.
//  HTTP and preferences are injectable for tests and non-Apple hosts.
//

import Foundation

#if canImport(CoreML)
import CoreML
#endif

/// Manages on-disk upscale models and remote catalog access.
public actor ModelManager {
    public static let defaultModelListURL = URL(string: "http://upscale.aidoku.app/models.json")!
    public static let enabledModelPreferenceKey = "Data.enabledModelFile"
    public static let supportedModelTypes: Set<String> = ["multiarray", "image"]

    private let modelsDirectory: URL
    private let modelListURL: URL
    private let http: any HTTPClient
    private let unarchiver: any FileUnarchiver
    private let preferences: any PreferenceStore
    private let fileManager: FileManager

    private var cachedModelList: ModelList?

#if canImport(CoreML)
    private var imageModelCache: [String: any ImageProcessingModel] = [:]
#endif

    public init(
        modelsDirectory: URL,
        modelListURL: URL = ModelManager.defaultModelListURL,
        http: any HTTPClient = URLSessionHTTPClient(),
        unarchiver: any FileUnarchiver = UnsupportedFileUnarchiver(),
        preferences: any PreferenceStore = InMemoryPreferenceStore(),
        fileManager: FileManager = .default
    ) {
        self.modelsDirectory = modelsDirectory
        self.modelListURL = modelListURL
        self.http = http
        self.unarchiver = unarchiver
        self.preferences = preferences
        self.fileManager = fileManager
    }

    // MARK: - Enabled model selection

    public func enabledModelFileName() -> String? {
        preferences.string(forKey: Self.enabledModelPreferenceKey)
    }

    public func setEnabledModel(fileName: String?) {
        preferences.set(fileName, forKey: Self.enabledModelPreferenceKey)
    }

    // MARK: - Catalog / installed

    /// Installed models discovered under `modelsDirectory`.
    public func installedModels() throws -> [ModelInfo] {
        try ensureModelsDirectory()
        let files = try fileManager.contentsOfDirectory(atPath: modelsDirectory.path)

        return files.compactMap { file -> ModelInfo? in
            guard file.hasSuffix(".mlpackage") || file.hasSuffix(".mlmodel") else { return nil }

            let fileURL = modelsDirectory.appendingPathComponent(file)
            var info = loadMetadata(forModelFile: file) ?? ModelInfo(file: file)
            info.file = file
            info.size = directoryOrFileSize(at: fileURL)
            return info
        }
    }

    /// Remote catalog models not already installed (and supported by type / min OS).
    public func availableModels(osMajorVersion: Int? = nil) async throws -> [ModelInfo] {
        try ensureModelsDirectory()
        let files = Set(try fileManager.contentsOfDirectory(atPath: modelsDirectory.path))
        let list = try await fetchModelList()
        let major = osMajorVersion ?? currentOSMajorVersion()

        return list.models.filter { model in
            if let miniOS = model.miniOS, let major, miniOS > major {
                return false
            }
            guard let type = model.type, Self.supportedModelTypes.contains(type) else {
                return false
            }
            let localName = (model.file as NSString).lastPathComponent
            return !files.contains(localName)
        }
    }

    /// Download a catalog entry into `modelsDirectory` and write sidecar metadata.
    public func downloadModel(_ model: ModelInfo) async throws {
        try ensureModelsDirectory()

        guard let remote = URL(string: model.file, relativeTo: modelListURL) else {
            throw UpscaleError.network("Invalid model URL: \(model.file)")
        }

        let fileName = (model.file as NSString).lastPathComponent
        let fileURL = modelsDirectory.appendingPathComponent(fileName)

        if fileName.hasSuffix(".mlpackage") {
            let tempZipURL = fileURL.appendingPathExtension("zip")
            let zipURL = remote.appendingPathExtension("zip")
            let (data, _) = try await http.data(from: zipURL)
            try data.write(to: tempZipURL, options: .atomic)

            if fileManager.fileExists(atPath: fileURL.path) {
                try fileManager.removeItem(at: fileURL)
            }
            do {
                try unarchiver.unzipItem(at: tempZipURL, to: fileURL)
            } catch {
                try? fileManager.removeItem(at: tempZipURL)
                throw error
            }
            try? fileManager.removeItem(at: tempZipURL)
        } else {
            let (data, _) = try await http.data(from: remote)
            try data.write(to: fileURL, options: .atomic)
        }

        var stored = model
        stored.file = fileName
        stored.size = nil
        let metadataURL = metadataURL(forModelFile: fileName)
        let encoded = try JSONEncoder().encode(stored)
        try encoded.write(to: metadataURL, options: .atomic)
    }

    /// Remove an installed model and its metadata; clears enablement if needed.
    public func removeModel(withFile modelFile: String) throws {
        let fileName = (modelFile as NSString).lastPathComponent
        let fileURL = modelsDirectory.appendingPathComponent(fileName)

        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
        }
        let meta = metadataURL(forModelFile: fileName)
        if fileManager.fileExists(atPath: meta.path) {
            try fileManager.removeItem(at: meta)
        }

#if canImport(CoreML)
        imageModelCache[fileName] = nil
#endif

        if enabledModelFileName() == fileName {
            setEnabledModel(fileName: nil)
        }
    }

    /// Drop cached remote catalog (forces re-fetch on next `availableModels`).
    public func invalidateCatalogCache() {
        cachedModelList = nil
    }

#if canImport(CoreML)
    /// Load the currently enabled CoreML processing model, if any.
    public func enabledProcessingModel() throws -> (any ImageProcessingModel)? {
        guard let fileName = enabledModelFileName() else { return nil }
        return try loadProcessingModel(info: ModelInfo(file: fileName))
    }

    /// Load a processing model by file name / metadata.
    public func loadProcessingModel(info: ModelInfo) throws -> (any ImageProcessingModel)? {
        try ensureModelsDirectory()
        let fileName = (info.file as NSString).lastPathComponent

        if let cached = imageModelCache[fileName] {
            return cached
        }

        var resolved = info
        if resolved.type == nil {
            if let meta = loadMetadata(forModelFile: fileName) {
                resolved = meta
                resolved.file = fileName
            }
        }

        guard let modelType = resolved.type?.lowercased() else {
            throw UpscaleError.modelLoadFailed("Missing type metadata for \(fileName)")
        }

        let fileURL = modelsDirectory.appendingPathComponent(fileName)
        guard fileManager.fileExists(atPath: fileURL.path) else {
            throw UpscaleError.modelNotFound(fileName)
        }

        let compiledURL = try MLModel.compileModel(at: fileURL)
        let mlModel = try MLModel(contentsOf: compiledURL)
        let config = resolved.rawConfig

        let model: (any ImageProcessingModel)?
        switch modelType {
        case "multiarray":
            model = MultiArrayModel(model: mlModel, config: config)
        case "image":
#if canImport(Vision) && canImport(CoreImage) && canImport(CoreGraphics)
            model = ImageModel(model: mlModel, config: config)
#else
            throw UpscaleError.unsupported("Image-type CoreML models require Vision + CoreImage")
#endif
        default:
            model = nil
        }

        if let model {
            imageModelCache[fileName] = model
        }
        return model
    }
#endif

    // MARK: - Helpers

    private func ensureModelsDirectory() throws {
        if !fileManager.fileExists(atPath: modelsDirectory.path) {
            try fileManager.createDirectory(
                at: modelsDirectory,
                withIntermediateDirectories: true
            )
        }
    }

    private func fetchModelList() async throws -> ModelList {
        if let cachedModelList {
            return cachedModelList
        }
        let (data, response) = try await http.data(from: modelListURL)
        if let httpResponse = response as? HTTPURLResponse,
           !(200..<300).contains(httpResponse.statusCode) {
            throw UpscaleError.network("HTTP \(httpResponse.statusCode) fetching model list")
        }
        do {
            let list = try JSONDecoder().decode(ModelList.self, from: data)
            cachedModelList = list
            return list
        } catch {
            throw UpscaleError.network("Failed to decode model list: \(error.localizedDescription)")
        }
    }

    private func metadataURL(forModelFile fileName: String) -> URL {
        modelsDirectory.appendingPathComponent(fileName + ".json")
    }

    private func loadMetadata(forModelFile fileName: String) -> ModelInfo? {
        let url = metadataURL(forModelFile: fileName)
        guard
            let data = try? Data(contentsOf: url),
            let meta = try? JSONDecoder().decode(ModelInfo.self, from: data)
        else {
            return nil
        }
        return meta
    }

    private func directoryOrFileSize(at url: URL) -> Int? {
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: url.path, isDirectory: &isDir) else {
            return nil
        }
        if isDir.boolValue {
            guard let enumerator = fileManager.enumerator(atPath: url.path) else { return nil }
            var total = 0
            for case let subpath as String in enumerator {
                let sub = url.appendingPathComponent(subpath)
                if let attrs = try? fileManager.attributesOfItem(atPath: sub.path),
                   let size = attrs[.size] as? NSNumber {
                    total += size.intValue
                }
            }
            return total
        } else if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
                  let size = attrs[.size] as? NSNumber {
            return size.intValue
        }
        return nil
    }

    private func currentOSMajorVersion() -> Int? {
#if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS) || os(macOS)
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion
#else
        nil
#endif
    }
}
