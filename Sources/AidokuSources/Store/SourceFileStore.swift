//
//  SourceFileStore.swift
//  AidokuSources
//
//  Installs `.aix` source packages (zip) and manages on-disk source trees.
//

import Foundation
import ZIPFoundation

public enum SourcePackageKind: String, Sendable, Hashable {
    /// Modern package with AidokuRunner payload.
    case modern
    /// Legacy package with `main.wasm` + `source.json`.
    case legacy
}

public struct SourcePackageManifest: Codable, Sendable, Hashable {
    public struct Info: Codable, Sendable, Hashable {
        public let id: String
        public let lang: String
        public let name: String
        public let version: Int
        public let url: String?
        public let urls: [String]?
        public let nsfw: Int?
    }

    public let info: Info
    public let languageSelectType: String?
    public let listings: [[String: String]]?
}

public struct UnpackedSourcePackage: Sendable {
    public var payloadDirectory: URL
    public var kind: SourcePackageKind
    public var sourceId: String
    public var manifest: SourcePackageManifest?
    /// Relative install path component (typically the source id).
    public var installPathComponent: String { sourceId }
}

public enum SourceFileStoreError: Error, Sendable, Equatable {
    case invalidPackage
    case missingPayload
    case invalidSourceKey(String)
    case io(String)
    case unzipFailed(String)
}

/// Parses and installs source package files under a root directory.
public actor SourceFileStore {
    public let rootDirectory: URL
    private let fileManager: FileManager

    public static let payloadDirectoryName = "Payload"
    public static let modernConfigName = "Payload/source.json" // also checked at root of payload
    public static let legacyManifestName = "source.json"
    public static let legacyWasmName = "main.wasm"

    public init(rootDirectory: URL, fileManager: FileManager = .default) {
        self.rootDirectory = rootDirectory
        self.fileManager = fileManager
        rootDirectory.createDirectory()
    }

    // MARK: - Path helpers

    public func directory(forSourceId id: String) -> URL {
        rootDirectory.appendingPathComponent(id, isDirectory: true)
    }

    /// Parse an install path / package key: strips extension and path noise.
    public static func parseInstallPath(_ path: String) -> String {
        var name = path
        // Drop query / fragment if a URL-looking string
        if let url = URL(string: path), url.scheme != nil {
            name = url.lastPathComponent
        } else {
            name = (path as NSString).lastPathComponent
        }
        let lower = name.lowercased()
        for ext in [".aix", ".zip", ".source"] where lower.hasSuffix(ext) {
            name = String(name.dropLast(ext.count))
            break
        }
        return name
    }

    /// Checks that a source key matches `^[A-Za-z0-9.\-]+$` and does not use a reserved builtin prefix.
    /// Parity with Shared `SourceManager.isValidSourceKey` (hasPrefix on reserved list).
    public static func isValidSourceKey(_ sourceKey: String, reservedPrefixes: [String] = []) -> Bool {
        guard !sourceKey.isEmpty else { return false }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: ".-"))
        guard sourceKey.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }

        let reserved = reservedPrefixes + [
            LocalSourceRunner.sourceKey,
            KomgaSourceRunner.sourceKeyPrefix,
            KavitaSourceRunner.sourceKeyPrefix,
            SuwayomiSourceRunner.sourceKeyPrefix,
        ]
        if reserved.contains(where: { sourceKey.hasPrefix($0) }) {
            return false
        }
        return true
    }

    // MARK: - Unzip / inspect

    /// Unzip an `.aix` (or zip) file into a temporary directory and inspect the payload.
    public func unpack(packageAt url: URL) throws -> UnpackedSourcePackage {
        let tempRoot = fileManager.temporaryDirectory
            .appendingPathComponent("AidokuSourceInstall-\(UUID().uuidString)", isDirectory: true)
        tempRoot.createDirectory()

        do {
            try fileManager.unzipItem(at: url, to: tempRoot)
        } catch {
            try? fileManager.removeItem(at: tempRoot)
            throw SourceFileStoreError.unzipFailed(error.localizedDescription)
        }

        let payload = resolvePayloadDirectory(in: tempRoot)
        guard let payload else {
            try? fileManager.removeItem(at: tempRoot)
            throw SourceFileStoreError.missingPayload
        }

        let kind = detectKind(in: payload)
        let sourceId: String
        var manifest: SourcePackageManifest?

        if let data = try? Data(contentsOf: payload.appendingPathComponent(Self.legacyManifestName)),
           let decoded = try? JSONDecoder().decode(SourcePackageManifest.self, from: data) {
            manifest = decoded
            sourceId = decoded.info.id
        } else if
            let data = try? Data(contentsOf: payload.appendingPathComponent("Source.json")),
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let id = obj["id"] as? String
        {
            sourceId = id
        } else {
            // Fall back to directory name
            sourceId = payload.lastPathComponent
        }

        return UnpackedSourcePackage(
            payloadDirectory: payload,
            kind: kind,
            sourceId: sourceId,
            manifest: manifest
        )
    }

    /// Install an already-unpacked payload into `rootDirectory/<id>/`.
    @discardableResult
    public func install(unpacked: UnpackedSourcePackage, replacing: Bool = true) throws -> URL {
        let destination = directory(forSourceId: unpacked.sourceId)
        if destination.exists {
            if replacing {
                try fileManager.removeItem(at: destination)
            } else {
                throw SourceFileStoreError.io("Source already installed at \(destination.path)")
            }
        }
        rootDirectory.createDirectory()
        do {
            try fileManager.moveItem(at: unpacked.payloadDirectory, to: destination)
        } catch {
            // copy if move fails across volumes
            do {
                try fileManager.copyItem(at: unpacked.payloadDirectory, to: destination)
                try? fileManager.removeItem(at: unpacked.payloadDirectory)
            } catch {
                throw SourceFileStoreError.io(error.localizedDescription)
            }
        }
        // Clean parent temp if empty-ish
        let parent = unpacked.payloadDirectory.deletingLastPathComponent()
        if parent.lastPathComponent.hasPrefix("AidokuSourceInstall-") {
            try? fileManager.removeItem(at: parent)
        }
        return destination
    }

    /// Unzip + install in one step.
    public func installPackage(at url: URL) throws -> (URL, UnpackedSourcePackage) {
        let unpacked = try unpack(packageAt: url)
        let dest = try install(unpacked: unpacked)
        var result = unpacked
        result = UnpackedSourcePackage(
            payloadDirectory: dest,
            kind: unpacked.kind,
            sourceId: unpacked.sourceId,
            manifest: unpacked.manifest
        )
        return (dest, result)
    }

    public func removeSource(id: String) throws {
        let dir = directory(forSourceId: id)
        if dir.exists {
            try fileManager.removeItem(at: dir)
        }
    }

    public func listInstalledDirectories() -> [URL] {
        (try? fileManager.contentsOfDirectory(
            at: rootDirectory,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ))?.filter { url in
            (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        } ?? []
    }

    // MARK: - Private

    private func resolvePayloadDirectory(in tempRoot: URL) -> URL? {
        let direct = tempRoot.appendingPathComponent(Self.payloadDirectoryName, isDirectory: true)
        if direct.exists { return direct }

        // Some packages unzip with a single top-level folder containing Payload
        if let children = try? fileManager.contentsOfDirectory(at: tempRoot, includingPropertiesForKeys: nil) {
            for child in children {
                let nested = child.appendingPathComponent(Self.payloadDirectoryName, isDirectory: true)
                if nested.exists { return nested }
                // Or the child itself is the payload (has source.json / main.wasm)
                if detectPackageFiles(in: child) { return child }
            }
            if detectPackageFiles(in: tempRoot) { return tempRoot }
        }
        return nil
    }

    private func detectPackageFiles(in dir: URL) -> Bool {
        fileManager.fileExists(atPath: dir.appendingPathComponent(Self.legacyManifestName).path)
            || fileManager.fileExists(atPath: dir.appendingPathComponent(Self.legacyWasmName).path)
            || fileManager.fileExists(atPath: dir.appendingPathComponent("Source.json").path)
    }

    private func detectKind(in payload: URL) -> SourcePackageKind {
        let hasWasm = fileManager.fileExists(atPath: payload.appendingPathComponent(Self.legacyWasmName).path)
        let hasLegacyManifest = fileManager.fileExists(atPath: payload.appendingPathComponent(Self.legacyManifestName).path)
        if hasWasm && hasLegacyManifest {
            return .legacy
        }
        return .modern
    }
}
