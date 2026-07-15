//
//  String+URL.swift
//  AidokuSources
//

import Foundation

extension String {
    /// Normalize a server string and return a URL that always ends with `/`.
    func urlWithTrailingSlash() -> URL? {
        var string = trimmingCharacters(in: .whitespacesAndNewlines)
        if string.last != "/" {
            string += "/"
        }
        return URL(string: string)
    }
}

extension URL {
    /// Whether this file URL exists on disk.
    var exists: Bool {
        FileManager.default.fileExists(atPath: path)
    }

    func createDirectory(withIntermediateDirectories: Bool = true) {
        try? FileManager.default.createDirectory(
            at: self,
            withIntermediateDirectories: withIntermediateDirectories
        )
    }
}
