//
//  DiskCache.swift
//  AidokuImages
//
//  File-backed cache for original image bytes with max-size eviction.
//

import Foundation

/// Disk cache storing raw response data. Keys are hashed into file names.
public final class DiskCache: @unchecked Sendable {
    public let directory: URL
    public var sizeLimit: Int

    private let lock = NSLock()
    private let fileManager: FileManager
    private var knownSize: Int?

    public init(
        name: String = "app.aidoku.AidokuImages.datacache",
        sizeLimit: Int = 500 * 1024 * 1024,
        fileManager: FileManager = .default,
        baseDirectory: URL? = nil
    ) throws {
        self.fileManager = fileManager
        self.sizeLimit = sizeLimit
        let root = baseDirectory
            ?? fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.directory = root.appendingPathComponent(name, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// Convenience for tests / in-memory-adjacent temp dirs.
    public static func temporary(
        sizeLimit: Int = 50 * 1024 * 1024
    ) throws -> DiskCache {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("AidokuImagesTests-\(UUID().uuidString)", isDirectory: true)
        return try DiskCache(
            name: "disk",
            sizeLimit: sizeLimit,
            baseDirectory: url
        )
    }

    public func data(forKey key: String) throws -> Data? {
        let url = fileURL(for: key)
        lock.lock()
        defer { lock.unlock() }
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        // Touch mtime for LRU.
        try? fileManager.setAttributes(
            [.modificationDate: Date()],
            ofItemAtPath: url.path
        )
        return try Data(contentsOf: url)
    }

    public func setData(_ data: Data, forKey key: String) throws {
        let url = fileURL(for: key)
        lock.lock()
        defer { lock.unlock() }

        if fileManager.fileExists(atPath: url.path) {
            if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
               let old = attrs[.size] as? NSNumber
            {
                knownSize = (knownSize ?? 0) - old.intValue
            }
            try? fileManager.removeItem(at: url)
        }

        try data.write(to: url, options: .atomic)
        knownSize = (knownSize ?? 0) + data.count
        try trimIfNeeded()
    }

    public func removeData(forKey key: String) throws {
        let url = fileURL(for: key)
        lock.lock()
        defer { lock.unlock() }
        guard fileManager.fileExists(atPath: url.path) else { return }
        if let attrs = try? fileManager.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? NSNumber
        {
            knownSize = (knownSize ?? 0) - size.intValue
        }
        try fileManager.removeItem(at: url)
    }

    public func removeAll() throws {
        lock.lock()
        defer { lock.unlock() }
        if fileManager.fileExists(atPath: directory.path) {
            try fileManager.removeItem(at: directory)
        }
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        knownSize = 0
    }

    public func totalSize() throws -> Int {
        lock.lock()
        defer { lock.unlock() }
        if let knownSize { return max(0, knownSize) }
        let size = try computeSize()
        knownSize = size
        return size
    }

    // MARK: - Private

    private func fileURL(for key: String) -> URL {
        let name = hashedName(key)
        return directory.appendingPathComponent(name)
    }

    private func hashedName(_ key: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in key.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return String(hash, radix: 16)
    }

    private func computeSize() throws -> Int {
        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total = 0
        for case let fileURL as URL in enumerator {
            let values = try fileURL.resourceValues(forKeys: [.fileSizeKey])
            total += values.fileSize ?? 0
        }
        return total
    }

    private struct FileEntry {
        let url: URL
        let size: Int
        let modified: Date
    }

    private func trimIfNeeded() throws {
        var total = try knownSize ?? computeSize()
        knownSize = total
        guard total > sizeLimit else { return }

        guard let enumerator = fileManager.enumerator(
            at: directory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var files: [FileEntry] = []
        for case let fileURL as URL in enumerator {
            let values = try fileURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            files.append(
                FileEntry(
                    url: fileURL,
                    size: values.fileSize ?? 0,
                    modified: values.contentModificationDate ?? .distantPast
                )
            )
        }
        files.sort { $0.modified < $1.modified }

        for file in files {
            guard total > sizeLimit else { break }
            try? fileManager.removeItem(at: file.url)
            total -= file.size
        }
        knownSize = max(0, total)
    }
}
