//
//  CustomSourceConfigTests.swift
//  AidokuSourcesTests
//

import AidokuDomain
import Foundation
import Testing
@testable import AidokuSources

@Suite struct CustomSourceConfigTests {
    @Test("Encode/decode demo")
    func demoRoundTrip() throws {
        let config = CustomSourceConfig.demo
        let data = config.encode()
        #expect(data[0] == 0)
        let decoded = try CustomSourceConfig(from: data)
        #expect(decoded == .demo)
    }

    @Test("Encode/decode local")
    func localRoundTrip() throws {
        let config = CustomSourceConfig.local
        let data = config.encode()
        #expect(data[0] == 2)
        let decoded = try CustomSourceConfig(from: data)
        #expect(decoded == .local)
    }

    @Test("Encode/decode komga")
    func komgaRoundTrip() throws {
        let config = CustomSourceConfig.komga(.init(
            key: "komga.home",
            name: "Home Server",
            server: "https://komga.local"
        ))
        let data = config.encode()
        #expect(data[0] == 1)
        let decoded = try CustomSourceConfig(from: data)
        guard case let .komga(values) = decoded else {
            Issue.record("Expected komga config")
            return
        }
        #expect(values.key == "komga.home")
        #expect(values.name == "Home Server")
        #expect(values.server == "https://komga.local")
    }

    @Test("Encode/decode kavita")
    func kavitaRoundTrip() throws {
        let config = CustomSourceConfig.kavita(.init(
            key: "kavita.nas",
            name: "NAS",
            server: "http://10.0.0.5:5000"
        ))
        let data = config.encode()
        #expect(data[0] == 3)
        let decoded = try CustomSourceConfig(from: data)
        guard case let .kavita(values) = decoded else {
            Issue.record("Expected kavita config")
            return
        }
        #expect(values.key == "kavita.nas")
        #expect(values.name == "NAS")
        #expect(values.server == "http://10.0.0.5:5000")
    }

    @Test("Encode/decode suwayomi")
    func suwayomiRoundTrip() throws {
        let config = CustomSourceConfig.suwayomi(.init(
            key: "suwayomi.pi",
            name: "Pi",
            server: "http://127.0.0.1:4567"
        ))
        let data = config.encode()
        #expect(data[0] == 4)
        let decoded = try CustomSourceConfig(from: data)
        guard case let .suwayomi(values) = decoded else {
            Issue.record("Expected suwayomi config")
            return
        }
        #expect(values.key == "suwayomi.pi")
        #expect(values.name == "Pi")
        #expect(values.server == "http://127.0.0.1:4567")
    }

    @Test("Rejects empty and invalid type")
    func invalidData() {
        #expect(throws: DecodingError.self) {
            _ = try CustomSourceConfig(from: Data())
        }
        #expect(throws: DecodingError.self) {
            _ = try CustomSourceConfig(from: Data([99]))
        }
    }

    @Test("Unicode names survive encode")
    func unicodeNames() throws {
        let config = CustomSourceConfig.komga(.init(
            key: "komga.日本語",
            name: "サーバー",
            server: "https://例.jp"
        ))
        let decoded = try CustomSourceConfig(from: config.encode())
        guard case let .komga(values) = decoded else {
            Issue.record("Expected komga")
            return
        }
        #expect(values.key == "komga.日本語")
        #expect(values.name == "サーバー")
        #expect(values.server == "https://例.jp")
    }
}
