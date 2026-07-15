//
//  JavaScriptHost.swift
//  AidokuSources
//
//  JavaScript host protocol + stub. QuickJS backend to be wired later.
//

import AidokuDomain
import Foundation

/// Placeholder that always reports unavailable / throws unsupported.
public struct StubJavaScriptHost: JavaScriptHost {
    public init() {}

    public func evaluate(_ script: String, contextName: String?) async throws -> String? {
        throw AidokuError.unsupported("JavaScriptHost is not available (QuickJS not linked)")
    }

    public func setGlobal(_ name: String, value: String) async throws {
        throw AidokuError.unsupported("JavaScriptHost is not available (QuickJS not linked)")
    }

    public func isAvailable() async -> Bool { false }
}

/*
 TODO(QuickJS):
  - Add `QuickJSJavaScriptHost` actor wrapping a dedicated serial executor
    (same isolation pattern as LegacyWasmExecutor).
  - Expose host functions (net/html/json/defaults/canvas) into JS globals.
  - Never call QuickJS from the cooperative thread pool without hopping to
    the dedicated executor.
  - Module layout:
        Sources/AidokuSources/Hosts/QuickJS/
          QuickJSEngine.swift
          QuickJSJavaScriptHost.swift
 */

/// Bundle of all host implementations used by an interpreter instance.
public struct SourceHostEnvironment: Sendable {
    public let net: any NetHost
    public let html: any HtmlHost
    public let json: any JsonHost
    public let defaults: any DefaultsHost
    public let canvas: any CanvasHost
    public let javascript: any JavaScriptHost

    public init(
        net: any NetHost,
        html: any HtmlHost,
        json: any JsonHost,
        defaults: any DefaultsHost,
        canvas: any CanvasHost,
        javascript: any JavaScriptHost = StubJavaScriptHost()
    ) {
        self.net = net
        self.html = html
        self.json = json
        self.defaults = defaults
        self.canvas = canvas
        self.javascript = javascript
    }

    /// Default production environment for a source id.
    public static func makeDefault(
        sourceId: String,
        settings: any SettingsStore,
        network: any NetworkClient = URLSessionNetworkClient()
    ) -> SourceHostEnvironment {
        SourceHostEnvironment(
            net: NetHostImpl(client: network),
            html: SwiftSoupHtmlHost(),
            json: FoundationJsonHost(),
            defaults: FileDefaultsHost(store: settings, sourceId: sourceId),
            canvas: CPURGBACanvasHost(),
            javascript: StubJavaScriptHost()
        )
    }
}
