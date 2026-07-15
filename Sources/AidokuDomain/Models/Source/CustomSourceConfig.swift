//
//  CustomSourceConfig.swift
//  AidokuDomain
//

import Foundation

/// Configuration for built-in / self-hosted custom sources.
public enum CustomSourceConfig: Hashable, Sendable {
    case demo
    case local
    case komga(KeyNameServer)
    case kavita(KeyNameServer)
    case suwayomi(KeyNameServer)

    public struct KeyNameServer: Hashable, Codable, Sendable {
        public var key: String
        public var name: String
        public var server: String

        public init(key: String, name: String, server: String) {
            self.key = key
            self.name = name
            self.server = server
        }
    }

    public var kind: Kind {
        switch self {
        case .demo: .demo
        case .local: .local
        case .komga: .komga
        case .kavita: .kavita
        case .suwayomi: .suwayomi
        }
    }

    public enum Kind: UInt8, Hashable, Sendable {
        case demo = 0
        case komga = 1
        case local = 2
        case kavita = 3
        case suwayomi = 4
    }
}

// MARK: - Binary encode / decode (wire-compatible with Shared)

extension CustomSourceConfig {
    public init(from data: Data) throws {
        guard data.count >= 1 else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: [],
                debugDescription: "Invalid byte count"
            ))
        }

        var currentIndex = data.startIndex.advanced(by: 1)

        func decodeString() throws -> String {
            let length: UInt64 = try decodeVarInt(data, currentIndex: &currentIndex)
            let endIndex = currentIndex.advanced(by: Int(truncatingIfNeeded: length))
            guard endIndex <= data.endIndex, endIndex >= currentIndex else {
                throw DecodingError.dataCorrupted(.init(
                    codingPath: [],
                    debugDescription: "Invalid string length"
                ))
            }
            let stringData = data[currentIndex..<endIndex]
            currentIndex = endIndex
            return String(data: stringData, encoding: .utf8) ?? ""
        }

        switch data[data.startIndex] {
        case 0:
            self = .demo
        case 1:
            let key = try decodeString()
            let name = try decodeString()
            let server = try decodeString()
            self = .komga(.init(key: key, name: name, server: server))
        case 2:
            self = .local
        case 3:
            let key = try decodeString()
            let name = try decodeString()
            let server = try decodeString()
            self = .kavita(.init(key: key, name: name, server: server))
        case 4:
            let key = try decodeString()
            let name = try decodeString()
            let server = try decodeString()
            self = .suwayomi(.init(key: key, name: name, server: server))
        default:
            throw DecodingError.dataCorrupted(.init(
                codingPath: [],
                debugDescription: "Invalid type"
            ))
        }
    }

    public func encode() -> Data {
        var bytes = Data()

        switch self {
        case .demo:
            bytes.append(0)
        case let .komga(config):
            bytes.append(1)
            for string in [config.key, config.name, config.server] {
                appendVarIntString(string, to: &bytes)
            }
        case .local:
            bytes.append(2)
        case let .kavita(config):
            bytes.append(3)
            for string in [config.key, config.name, config.server] {
                appendVarIntString(string, to: &bytes)
            }
        case let .suwayomi(config):
            bytes.append(4)
            for string in [config.key, config.name, config.server] {
                appendVarIntString(string, to: &bytes)
            }
        }

        return bytes
    }
}

private func appendVarIntString(_ string: String, to data: inout Data) {
    let utf8 = [UInt8](string.utf8)
    encodeVarInt(UInt64(utf8.count), into: &data)
    data.append(contentsOf: utf8)
}

private func encodeVarInt(_ n: UInt64, into data: inout Data) {
    let start = data.count
    var value = n
    for offset in 0..<10 {
        data.append(UInt8(truncatingIfNeeded: value.littleEndian))
        if value < 128 {
            break
        }
        data[start + offset] |= 0x80
        value >>= 7
    }
}

private func decodeVarInt<T: FixedWidthInteger>(_ data: Data, currentIndex: inout Data.Index) throws -> T {
    var result: T = 0
    var shift: T = 0
    while currentIndex < data.endIndex {
        let byte = data[currentIndex]
        currentIndex = data.index(after: currentIndex)
        result |= T(byte & 0x7F) << shift
        if byte & 0x80 == 0 {
            return result
        }
        shift += 7
    }
    throw DecodingError.dataCorrupted(.init(
        codingPath: [],
        debugDescription: "Invalid varint encoding"
    ))
}
