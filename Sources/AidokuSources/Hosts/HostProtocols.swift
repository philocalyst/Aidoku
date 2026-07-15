//
//  HostProtocols.swift
//  AidokuSources
//
//  Host ABI surface exposed to source interpreters (legacy wasm + future QuickJS).
//  All APIs are async-first — no DispatchSemaphore on the cooperative pool.
//

import Foundation

// MARK: - Net

public struct HostHTTPRequest: Sendable, Hashable {
    public var id: Int32
    public var url: String?
    public var method: HTTPMethod?
    public var headers: [String: String]
    public var body: Data?

    public init(
        id: Int32,
        url: String? = nil,
        method: HTTPMethod? = nil,
        headers: [String: String] = [:],
        body: Data? = nil
    ) {
        self.id = id
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
    }
}

public struct HostHTTPResponse: Sendable {
    public var data: Data
    public var statusCode: Int
    public var headers: [String: String]

    public init(data: Data, statusCode: Int, headers: [String: String] = [:]) {
        self.data = data
        self.statusCode = statusCode
        self.headers = headers
    }
}

public protocol NetHost: Sendable {
    /// Create a new request handle.
    func createRequest() async -> Int32
    func setURL(_ url: String, requestId: Int32) async
    func setMethod(_ method: HTTPMethod, requestId: Int32) async
    func setHeader(name: String, value: String, requestId: Int32) async
    func setBody(_ body: Data, requestId: Int32) async
    /// Perform the request asynchronously. Never blocks the cooperative pool.
    func send(requestId: Int32) async throws -> HostHTTPResponse
    func close(requestId: Int32) async
    func getRequest(_ requestId: Int32) async -> HostHTTPRequest?
    func setRateLimit(_ limit: Int, periodSeconds: TimeInterval) async
}

// MARK: - Html

/// HTML document/element handles are opaque `Int32` ids owned by the host implementation.
public protocol HtmlHost: Sendable {
    func parse(_ html: String, baseURI: String?) async throws -> Int32
    func parseFragment(_ html: String, baseURI: String?) async throws -> Int32
    func select(_ node: Int32, css: String) async throws -> Int32
    func attr(_ node: Int32, name: String) async throws -> String
    func text(_ node: Int32) async throws -> String
    func untrimmedText(_ node: Int32) async throws -> String
    func ownText(_ node: Int32) async throws -> String
    func html(_ node: Int32) async throws -> String
    func outerHtml(_ node: Int32) async throws -> String
    func data(_ node: Int32) async throws -> String
    func first(_ node: Int32) async throws -> Int32?
    func last(_ node: Int32) async throws -> Int32?
    func next(_ node: Int32) async throws -> Int32?
    func previous(_ node: Int32) async throws -> Int32?
    func array(_ node: Int32) async throws -> [Int32]
    func baseURI(_ node: Int32) async throws -> String
    func body(_ node: Int32) async throws -> Int32?
    func id(_ node: Int32) async throws -> String
    func tagName(_ node: Int32) async throws -> String
    func className(_ node: Int32) async throws -> String
    func hasClass(_ node: Int32, className: String) async throws -> Bool
    func hasAttr(_ node: Int32, name: String) async throws -> Bool
    func setText(_ node: Int32, text: String) async throws
    func setHtml(_ node: Int32, html: String) async throws
    func prepend(_ node: Int32, html: String) async throws
    func append(_ node: Int32, html: String) async throws
    func escape(_ text: String) async -> String
    func unescape(_ text: String) async -> String
    func release(_ node: Int32) async
}

// MARK: - Json

/// Recursive, fully `Sendable` JSON value tree used by `JsonHost`.
public enum JSONValue: Sendable, Hashable, Codable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let double = try? container.decode(Double.self) {
            self = .number(double)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else if let array = try? container.decode([JSONValue].self) {
            self = .array(array)
        } else if let object = try? container.decode([String: JSONValue].self) {
            self = .object(object)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null:
            try container.encodeNil()
        case let .bool(value):
            try container.encode(value)
        case let .number(value):
            try container.encode(value)
        case let .string(value):
            try container.encode(value)
        case let .array(value):
            try container.encode(value)
        case let .object(value):
            try container.encode(value)
        }
    }

    public var isNull: Bool {
        if case .null = self { return true }
        return false
    }

    public var boolValue: Bool? {
        if case let .bool(v) = self { return v }
        return nil
    }

    public var numberValue: Double? {
        if case let .number(v) = self { return v }
        return nil
    }

    public var stringValue: String? {
        if case let .string(v) = self { return v }
        return nil
    }

    public var arrayValue: [JSONValue]? {
        if case let .array(v) = self { return v }
        return nil
    }

    public var objectValue: [String: JSONValue]? {
        if case let .object(v) = self { return v }
        return nil
    }
}

public protocol JsonHost: Sendable {
    /// Parse JSON into an opaque value handle (array or object).
    func parse(_ data: Data) async throws -> Int32
    func release(_ handle: Int32) async
    /// Read a previously parsed handle as a Sendable JSON tree.
    func readValue(_ handle: Int32) async -> JSONValue?
}

// MARK: - Defaults

public protocol DefaultsHost: Sendable {
    func get(key: String) async -> SettingsValue?
    func set(key: String, value: SettingsValue) async
    func remove(key: String) async
}

// MARK: - Canvas (page image processing hooks)

/// RGBA8 pixel buffer used by page processors (no UIKit / CoreImage required).
public struct RGBAImage: Sendable, Hashable {
    public var width: Int
    public var height: Int
    /// Row-major RGBA bytes (`width * height * 4`).
    public var pixels: Data

    public init(width: Int, height: Int, pixels: Data) {
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    public var byteCount: Int { width * height * 4 }

    public static func empty(width: Int, height: Int) -> RGBAImage {
        RGBAImage(width: width, height: height, pixels: Data(count: width * height * 4))
    }
}

public enum CanvasBlendMode: String, Sendable, Hashable {
    case copy
    case sourceOver
}

public protocol CanvasHost: Sendable {
    /// Allocate a new canvas handle with the given dimensions (transparent black).
    func create(width: Int, height: Int) async throws -> Int32
    /// Load an RGBA image into a new canvas.
    func create(from image: RGBAImage) async throws -> Int32
    func getImage(_ canvasId: Int32) async throws -> RGBAImage
    func getWidth(_ canvasId: Int32) async throws -> Int
    func getHeight(_ canvasId: Int32) async throws -> Int
    func fill(_ canvasId: Int32, r: UInt8, g: UInt8, b: UInt8, a: UInt8) async throws
    func setPixel(_ canvasId: Int32, x: Int, y: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8) async throws
    func getPixel(_ canvasId: Int32, x: Int, y: Int) async throws -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8)
    /// Draw `source` onto `destination` at (dx, dy).
    func draw(
        source: Int32,
        destination: Int32,
        dx: Int,
        dy: Int,
        blend: CanvasBlendMode
    ) async throws
    /// Crop a region into a new canvas.
    func crop(_ canvasId: Int32, x: Int, y: Int, width: Int, height: Int) async throws -> Int32
    /// Resize into a new canvas using nearest-neighbor (CPU stub).
    func resize(_ canvasId: Int32, width: Int, height: Int) async throws -> Int32
    /// Copy a horizontal strip (used by page de-scramblers).
    func copyRow(_ canvasId: Int32, fromY: Int, toY: Int, height: Int) async throws
    /// Copy a vertical strip.
    func copyColumn(_ canvasId: Int32, fromX: Int, toX: Int, width: Int) async throws
    func release(_ canvasId: Int32) async
}

// MARK: - JavaScript

public protocol JavaScriptHost: Sendable {
    /// Evaluate a script in the host context. Throws if unsupported.
    func evaluate(_ script: String, contextName: String?) async throws -> String?
    /// Inject a global string value.
    func setGlobal(_ name: String, value: String) async throws
    func isAvailable() async -> Bool
}
