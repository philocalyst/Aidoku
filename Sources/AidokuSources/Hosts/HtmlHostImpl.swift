//
//  HtmlHostImpl.swift
//  AidokuSources
//
//  SwiftSoup-backed HTML host.
//

import AidokuDomain
import Foundation
import SwiftSoup

public actor SwiftSoupHtmlHost: HtmlHost {
    private var nextId: Int32 = 0
    private var nodes: [Int32: Any] = [:]

    public init() {}

    private func store(_ value: Any) -> Int32 {
        nextId += 1
        nodes[nextId] = value
        return nextId
    }

    private func element(for id: Int32) throws -> Element {
        guard let value = nodes[id] else {
            throw AidokuError.invalidData("Unknown HTML node \(id)")
        }
        if let el = value as? Element { return el }
        if let doc = value as? Document { return doc }
        if let elements = value as? Elements, let first = elements.first() { return first }
        throw AidokuError.invalidData("Node \(id) is not an Element")
    }

    private func elements(for id: Int32) throws -> Elements {
        guard let value = nodes[id] else {
            throw AidokuError.invalidData("Unknown HTML node \(id)")
        }
        if let elements = value as? Elements { return elements }
        if let el = value as? Element {
            let e = Elements()
            e.add(el)
            return e
        }
        throw AidokuError.invalidData("Node \(id) is not an Elements collection")
    }

    public func parse(_ html: String, baseURI: String?) async throws -> Int32 {
        let doc: Document
        if let baseURI {
            doc = try SwiftSoup.parse(html, baseURI)
        } else {
            doc = try SwiftSoup.parse(html)
        }
        return store(doc)
    }

    public func parseFragment(_ html: String, baseURI: String?) async throws -> Int32 {
        let doc: Document
        if let baseURI {
            doc = try SwiftSoup.parseBodyFragment(html, baseURI)
        } else {
            doc = try SwiftSoup.parseBodyFragment(html)
        }
        return store(doc)
    }

    public func select(_ node: Int32, css: String) async throws -> Int32 {
        let el = try element(for: node)
        let selected = try el.select(css)
        return store(selected)
    }

    public func attr(_ node: Int32, name: String) async throws -> String {
        try element(for: node).attr(name)
    }

    public func text(_ node: Int32) async throws -> String {
        try element(for: node).text()
    }

    public func untrimmedText(_ node: Int32) async throws -> String {
        // SwiftSoup's text() trims/normalizes; ownText is closer for single nodes.
        try element(for: node).ownText()
    }

    public func ownText(_ node: Int32) async throws -> String {
        try element(for: node).ownText()
    }

    public func html(_ node: Int32) async throws -> String {
        try element(for: node).html()
    }

    public func outerHtml(_ node: Int32) async throws -> String {
        try element(for: node).outerHtml()
    }

    public func data(_ node: Int32) async throws -> String {
        try element(for: node).data()
    }

    public func first(_ node: Int32) async throws -> Int32? {
        let elements = try elements(for: node)
        guard let first = elements.first() else { return nil }
        return store(first)
    }

    public func last(_ node: Int32) async throws -> Int32? {
        let elements = try elements(for: node)
        guard let last = elements.last() else { return nil }
        return store(last)
    }

    public func next(_ node: Int32) async throws -> Int32? {
        guard let next = try element(for: node).nextElementSibling() else { return nil }
        return store(next)
    }

    public func previous(_ node: Int32) async throws -> Int32? {
        guard let prev = try element(for: node).previousElementSibling() else { return nil }
        return store(prev)
    }

    public func array(_ node: Int32) async throws -> [Int32] {
        let elements = try elements(for: node)
        var result: [Int32] = []
        result.reserveCapacity(elements.size())
        for element in elements {
            result.append(store(element))
        }
        return result
    }

    public func baseURI(_ node: Int32) async throws -> String {
        // SwiftSoup exposes `getBaseUri()` publicly; `baseUri` is internal.
        try element(for: node).getBaseUri()
    }

    public func body(_ node: Int32) async throws -> Int32? {
        guard let body = try element(for: node).ownerDocument()?.body() else { return nil }
        return store(body)
    }

    public func id(_ node: Int32) async throws -> String {
        try element(for: node).id()
    }

    public func tagName(_ node: Int32) async throws -> String {
        try element(for: node).tagName()
    }

    public func className(_ node: Int32) async throws -> String {
        try element(for: node).className()
    }

    public func hasClass(_ node: Int32, className: String) async throws -> Bool {
        try element(for: node).hasClass(className)
    }

    public func hasAttr(_ node: Int32, name: String) async throws -> Bool {
        try element(for: node).hasAttr(name)
    }

    public func setText(_ node: Int32, text: String) async throws {
        try element(for: node).text(text)
    }

    public func setHtml(_ node: Int32, html: String) async throws {
        try element(for: node).html(html)
    }

    public func prepend(_ node: Int32, html: String) async throws {
        try element(for: node).prepend(html)
    }

    public func append(_ node: Int32, html: String) async throws {
        try element(for: node).append(html)
    }

    public func escape(_ text: String) async -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    public func unescape(_ text: String) async -> String {
        (try? Entities.unescape(text)) ?? text
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    public func release(_ node: Int32) async {
        nodes[node] = nil
    }
}
