//
//  LegacyWasmExecutor.swift
//  AidokuSources
//
//  Dedicated serial executor per legacy source.
//
//  Design
//  ------
//  Legacy wasm3 sources historically blocked the cooperative thread pool via
//  `DispatchSemaphore.wait` inside WasmNet host imports. Swift 6 concurrency
//  forbids that pattern.
//
//  Solution: every legacy source owns a **private serial DispatchQueue**. A
//  `LegacySourceSerialExecutor` (SerialExecutor) enqueues actor jobs onto that
//  queue. All wasm calls and host imports that need synchronous callbacks run
//  on that queue only — never on the global cooperative pool.
//
//  Host imports (Net/Html/Json/Defaults/Canvas) are async-first. When wasm3
//  requires a synchronous result, the host bridges via:
//    - Running *on* the dedicated queue (already isolated)
//    - Using async NetHost from a nested run-loop **only on that queue**
//      (never on actors using the default executor)
//
//  TODO(wasm3 linking):
//  1. Import Wasm3 package when AidokuSources target is wired in Package.swift.
//  2. Load `main.wasm` bytes from `packageURL`.
//  3. Create Environment + Runtime (stackSize: 512 * 1024).
//  4. parseAndLoadModule; keep Module in `module` storage.
//  5. Link host functions from SourceHostEnvironment:
//       env.print / env.abort
//       net.*  → NetHost (async send bridged on this queue)
//       html.* → HtmlHost
//       json.* → JsonHost
//       defaults.* → DefaultsHost
//       canvas.* → CanvasHost (page image hooks)
//       aidoku.* / std.* → value store (port WasmGlobalStore)
//  6. Call initialize / get_manga_list / etc. via findFunction.
//  7. On abort, yield out of wasm (Wasm3.yieldNext) without crashing.
//

import AidokuDomain
import Foundation

// MARK: - Serial executor

/// SerialExecutor backed by a private DispatchQueue.
public final class LegacySourceSerialExecutor: SerialExecutor, @unchecked Sendable {
    public let label: String
    private let queue: DispatchQueue

    public init(sourceId: String) {
        self.label = "aidoku.legacy-source.\(sourceId)"
        self.queue = DispatchQueue(label: label, qos: .userInitiated)
    }

    public func enqueue(_ job: UnownedJob) {
        queue.async {
            job.runSynchronously(on: self.asUnownedSerialExecutor())
        }
    }

    public func asUnownedSerialExecutor() -> UnownedSerialExecutor {
        UnownedSerialExecutor(ordinary: self)
    }

    /// Run a synchronous closure on the dedicated queue (for wasm3 FFI).
    public func sync<T>(_ body: () throws -> T) rethrows -> T {
        try queue.sync(execute: body)
    }
}

// MARK: - Executor

/// Per-source wasm runtime skeleton.
public actor LegacyWasmExecutor {
    public nonisolated let unownedExecutor: UnownedSerialExecutor

    public let sourceId: String
    public let packageURL: URL
    public let hostEnvironment: SourceHostEnvironment

    private let serialExecutor: LegacySourceSerialExecutor

    // TODO(wasm3): store Environment / Runtime / Module here
    // private var environment: Environment?
    // private var runtime: Runtime?
    // private var module: Module?

    /// Opaque std value store (descriptor → value), port of WasmGlobalStore.
    private var stdDescriptors: [Int32: Any] = [:]
    private var stdDescriptorPointer: Int32 = -1
    private var isLoaded = false

    public init(
        sourceId: String,
        packageURL: URL,
        hostEnvironment: SourceHostEnvironment? = nil,
        settings: (any SettingsStore)? = nil
    ) {
        self.sourceId = sourceId
        self.packageURL = packageURL
        let executor = LegacySourceSerialExecutor(sourceId: sourceId)
        self.serialExecutor = executor
        self.unownedExecutor = executor.asUnownedSerialExecutor()

        if let hostEnvironment {
            self.hostEnvironment = hostEnvironment
        } else {
            let store = settings ?? FileSettingsStore.inMemory()
            self.hostEnvironment = .makeDefault(sourceId: sourceId, settings: store)
        }
    }

    // MARK: - Lifecycle

    /// Load wasm module from package directory.
    public func load() async throws {
        guard !isLoaded else { return }
        let wasmURL = packageURL.appendingPathComponent("main.wasm")
        guard FileManager.default.fileExists(atPath: wasmURL.path) else {
            throw AidokuError.io("main.wasm not found at \(wasmURL.path)")
        }
        let bytes = try Data(contentsOf: wasmURL)
        try linkAndInstantiate(bytes: [UInt8](bytes))
        isLoaded = true
    }

    /// TODO(wasm3): implement real instantiation.
    private func linkAndInstantiate(bytes: [UInt8]) throws {
        // TODO(wasm3 linking):
        // let env = try Environment()
        // let runtime = try env.createRuntime(stackSize: 512 * 1024)
        // let module = try runtime.parseAndLoadModule(bytes: bytes)
        // self.environment = env
        // self.runtime = runtime
        // self.module = module
        // exportHostFunctions(into: module)
        //
        // For now we only validate non-empty payload so install paths can be tested.
        guard !bytes.isEmpty else {
            throw AidokuError.invalidData("Empty wasm module")
        }
        // Intentionally not throwing — skeleton allows package install without wasm3.
    }

    /*
    private func exportHostFunctions(into module: Module) {
        // Link print/abort, WasmAidoku, WasmStd, WasmDefaults, Net, Json, Html, Canvas
    }
    */

    // MARK: - Value store

    public func storeStdValue(_ value: Any?) -> Int32 {
        stdDescriptorPointer += 1
        stdDescriptors[stdDescriptorPointer] = value as Any
        return stdDescriptorPointer
    }

    public func readStdValue(_ descriptor: Int32) -> Any? {
        stdDescriptors[descriptor]
    }

    public func removeStdValue(_ descriptor: Int32) {
        stdDescriptors[descriptor] = nil
    }

    // MARK: - Wasm entrypoints (skeleton)

    public func callInitialize() async throws {
        try await ensureLoaded()
        // TODO(wasm3): try module.findFunction(name: "initialize").call()
    }

    public func callGetMangaList(filtersDescriptor: Int32, page: Int32) async throws -> Int32 {
        try await ensureLoaded()
        // TODO(wasm3): return try module.findFunction(name: "get_manga_list").call(filtersDescriptor, page)
        throw AidokuError.unsupported("Legacy wasm3 not linked — inject real loader or link Wasm3")
    }

    public func callGetMangaListing(listingDescriptor: Int32, page: Int32) async throws -> Int32 {
        try await ensureLoaded()
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func callGetMangaDetails(mangaDescriptor: Int32) async throws -> Int32 {
        try await ensureLoaded()
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func callGetChapterList(mangaDescriptor: Int32) async throws -> Int32 {
        try await ensureLoaded()
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func callGetPageList(chapterDescriptor: Int32) async throws -> Int32 {
        try await ensureLoaded()
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func callHandleURL(urlDescriptor: Int32) async throws -> Int32 {
        try await ensureLoaded()
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func callHandleNotification(notificationDescriptor: Int32) async throws {
        try await ensureLoaded()
        // TODO(wasm3): try module.findFunction(name: "handle_notification").call(notificationDescriptor)
    }

    public func callModifyImageRequest(requestId: Int32) async throws {
        try await ensureLoaded()
        // TODO(wasm3): optional function modify_image_request
    }

    private func ensureLoaded() async throws {
        if !isLoaded {
            try await load()
        }
    }
}

// MARK: - Runner bridge

/// SourceRunner that drives a LegacyWasmExecutor.
public struct LegacySourceRunnerBridge: SourceRunner {
    public let features: SourceFeatures
    private let executor: LegacyWasmExecutor
    private let manifest: SourcePackageManifest

    public init(executor: LegacyWasmExecutor, manifest: SourcePackageManifest) {
        self.executor = executor
        self.manifest = manifest
        self.features = SourceFeatures(
            providesListings: true,
            providesHome: false,
            providesImageRequests: true,
            handlesNotifications: true,
            handlesDeepLinks: true
        )
    }

    public func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult {
        // TODO(wasm3): store filters + TitleFilter, call get_manga_list, map result
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func getMangaList(listing: Listing, page: Int) async throws -> MangaPageResult {
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry {
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        throw AidokuError.unsupported("Legacy wasm3 not linked")
    }

    public func handleNotification(notification: String) async throws {
        let desc = await executor.storeStdValue(notification)
        try await executor.callHandleNotification(notificationDescriptor: desc)
        await executor.removeStdValue(desc)
    }
}
