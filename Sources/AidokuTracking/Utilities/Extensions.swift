//
//  Extensions.swift
//  AidokuTracking
//

import Foundation

extension Dictionary where Key == String, Value == String {
    func percentEncoded() -> Data? {
        map { key, value in
            let escapedKey = key.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let escapedValue = value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return escapedKey + "=" + escapedValue
        }
        .joined(separator: "&")
        .data(using: .utf8)
    }
}

extension String {
    func take(first count: Int) -> String {
        count < self.count
            ? String(self[self.startIndex..<self.index(self.startIndex, offsetBy: count)])
            : self
    }

    func date(format: String) -> Date? {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter.date(from: self)
    }
}

extension Date {
    func dateString(format: String) -> String? {
        let formatter = DateFormatter()
        formatter.dateFormat = format
        return formatter.string(from: self)
    }
}

extension URL {
    var queryParameters: [String: String]? {
        get {
            guard
                let components = URLComponents(url: self, resolvingAgainstBaseURL: true),
                let queryItems = components.queryItems
            else { return nil }
            return queryItems.reduce(into: [String: String]()) { result, item in
                result[item.name] = item.value
            }
        }
        set {
            var components = URLComponents(url: self, resolvingAgainstBaseURL: true)
            components?.queryItems = newValue?.map {
                URLQueryItem(name: $0.key, value: $0.value)
            }
            if let url = components?.url {
                self = url
            }
        }
    }
}

extension Sequence where Self: Sendable, Element: Sendable {
    func concurrentMap<T: Sendable>(
        _ transform: @Sendable @escaping (Element) async throws -> T
    ) async rethrows -> [T] {
        let tasks = map { element in
            Task {
                try await transform(element)
            }
        }
        return try await tasks.asyncMap { task in
            try await task.value
        }
    }
}

extension Sequence where Element: Sendable {
    func asyncMap<T: Sendable>(
        _ transform: @Sendable (Element) async throws -> T
    ) async rethrows -> [T] {
        var values: [T] = []
        values.reserveCapacity(underestimatedCount)
        for element in self {
            let value = try await transform(element)
            values.append(value)
        }
        return values
    }
}

extension String {
    func withTrailingSlash() -> String {
        var string = trimmingCharacters(in: .whitespacesAndNewlines)
        if string.last != "/" {
            string += "/"
        }
        return string
    }
}
