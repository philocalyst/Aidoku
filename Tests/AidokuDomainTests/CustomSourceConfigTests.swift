//
//  CustomSourceConfigTests.swift
//  AidokuDomainTests
//

import AidokuDomain
import XCTest

final class CustomSourceConfigTests: XCTestCase {
    func testDemoAndLocal() throws {
        let demo = CustomSourceConfig.demo
        let demoData = demo.encode()
        XCTAssertEqual(try CustomSourceConfig(from: demoData), .demo)

        let local = CustomSourceConfig.local
        XCTAssertEqual(try CustomSourceConfig(from: local.encode()), .local)
    }

    func testKomgaRoundTrip() throws {
        let config = CustomSourceConfig.komga(.init(key: "k1", name: "Home", server: "https://komga.local"))
        let decoded = try CustomSourceConfig(from: config.encode())
        guard case let .komga(server) = decoded else {
            return XCTFail("expected komga")
        }
        XCTAssertEqual(server.key, "k1")
        XCTAssertEqual(server.name, "Home")
        XCTAssertEqual(server.server, "https://komga.local")
    }

    func testKavitaAndSuwayomi() throws {
        let kavita = CustomSourceConfig.kavita(.init(key: "kv", name: "K", server: "http://k"))
        XCTAssertEqual(try CustomSourceConfig(from: kavita.encode()), kavita)

        let suw = CustomSourceConfig.suwayomi(.init(key: "sw", name: "S", server: "http://s"))
        XCTAssertEqual(try CustomSourceConfig(from: suw.encode()), suw)
    }

    func testEmptyDataThrows() {
        XCTAssertThrowsError(try CustomSourceConfig(from: Data()))
    }

    func testInvalidTypeThrows() {
        XCTAssertThrowsError(try CustomSourceConfig(from: Data([99])))
    }
}
