//
//  SourceService.swift
//  AidokuSources
//
//  Actor replacement for Shared SourceManager — full install / pin / list / custom API.
//

import AidokuDomain
import Foundation

public actor SourceService {
    public static let languageCodes = [
        "multi", "en", "ca", "de", "es", "fr", "id", "it", "pl", "pt-br", "vi", "tr", "ru", "ar", "zh", "zh-hans", "ja", "ko",
    ]

    public static let pinnedListKey = "Browse.pinnedList"
    public static let sourceListsKey = "Browse.sourceLists"

    private let fileStore: SourceFileStore
    private let settings: any SettingsStore
    private let network: any NetworkClient
    private let eventBus: AppEventBus?

    private var sources: [InstalledSource] = []
    private var sourceLists: [SourceList] = []
    private var sourceListURLs: [URL] = []
    private var sourceListLanguages: Set<String> = []
    private var pinnedIDs: [String] = []

    /// Optional factory for modern interpreter packages (AidokuRunner). Injected by app.
    public var modernSourceLoader: (@Sendable (URL) async throws -> InstalledSource)?
    /// Optional factory for legacy wasm packages. Injected by app / LegacyWasmExecutor.
    public var legacySourceLoader: (@Sendable (URL, SourcePackageManifest?) async throws -> InstalledSource)?

    public init(
        fileStore: SourceFileStore,
        settings: any SettingsStore,
        network: any NetworkClient = URLSessionNetworkClient(),
        eventBus: AppEventBus? = nil
    ) {
        self.fileStore = fileStore
        self.settings = settings
        self.network = network
        self.eventBus = eventBus
    }

    public func setModernSourceLoader(_ loader: (@Sendable (URL) async throws -> InstalledSource)?) {
        modernSourceLoader = loader
    }

    public func setLegacySourceLoader(
        _ loader: (@Sendable (URL, SourcePackageManifest?) async throws -> InstalledSource)?
    ) {
        legacySourceLoader = loader
    }

    // MARK: - Lifecycle

    public func load() async {
        if let list = await settings.getStringArray(Self.pinnedListKey) {
            pinnedIDs = list
        }
        if let urls = await settings.getStringArray(Self.sourceListsKey) {
            sourceListURLs = urls.compactMap { URL(string: $0) }
        }
        await reloadSources()
        await loadSourceLists(reload: true)
    }

    public func snapshot() -> SourceServiceSnapshot {
        SourceServiceSnapshot(
            sources: sources.map(\.descriptor),
            pinnedIDs: pinnedIDs,
            sourceLists: sourceLists,
            sourceListURLs: sourceListURLs,
            sourceListLanguages: sourceListLanguages
        )
    }

    public func installedSources() -> [InstalledSource] {
        sources
    }

    public func source(for id: String) -> InstalledSource? {
        sources.first { $0.id == id }
    }

    public func hasSourceInstalled(id: String) -> Bool {
        sources.contains { $0.id == id }
    }

    public var localSourceInstalled: Bool {
        sources.contains { $0.id == LocalSourceRunner.sourceKey }
    }

    // MARK: - Install

    @discardableResult
    public func importSource(from url: URL) async throws -> InstalledSource {
        let packageURL: URL
        if url.isFileURL {
            packageURL = url
        } else {
            packageURL = try await network.download(for: NetworkRequest(url: url))
        }

        let (destination, unpacked) = try await fileStore.installPackage(at: packageURL)

        guard SourceFileStore.isValidSourceKey(unpacked.sourceId) else {
            try? await fileStore.removeSource(id: unpacked.sourceId)
            throw SourceFileStoreError.invalidSourceKey(unpacked.sourceId)
        }

        // Remove previous install from memory
        if let idx = sources.firstIndex(where: { $0.id == unpacked.sourceId }) {
            sources.remove(at: idx)
        }

        let installed: InstalledSource
        switch unpacked.kind {
        case .legacy:
            if let legacySourceLoader {
                installed = try await legacySourceLoader(destination, unpacked.manifest)
            } else {
                installed = try makeLegacyPlaceholder(at: destination, manifest: unpacked.manifest)
            }
        case .modern:
            if let modernSourceLoader {
                installed = try await modernSourceLoader(destination)
            } else {
                installed = try makeModernPlaceholder(at: destination, manifest: unpacked.manifest)
            }
        }

        sources.append(installed)
        sortSources()
        await publishChange()
        return installed
    }

    public func remove(source id: String) async {
        guard let installed = source(for: id) else { return }
        await removeSettings(for: id)
        try? await fileStore.removeSource(id: id)
        sources.removeAll { $0.id == id }
        pinnedIDs.removeAll { $0 == id }
        await settings.set(pinnedIDs, forKey: Self.pinnedListKey)
        await publishChange()
        _ = installed
    }

    public func remove(source: InstalledSource) async {
        await remove(source: source.id)
    }

    public func clearSources() async {
        for source in sources {
            if let url = source.url {
                try? FileManager.default.removeItem(at: url)
            }
            await removeSettings(for: source.id)
        }
        sources = []
        pinnedIDs = []
        await settings.set(pinnedIDs, forKey: Self.pinnedListKey)
        await publishChange()
    }

    // MARK: - Pin

    public func pin(sourceId: String) async {
        guard !pinnedIDs.contains(sourceId) else { return }
        pinnedIDs.append(sourceId)
        await settings.set(pinnedIDs, forKey: Self.pinnedListKey)
        await publishChange()
    }

    public func unpin(sourceId: String) async {
        pinnedIDs.removeAll { $0 == sourceId }
        await settings.set(pinnedIDs, forKey: Self.pinnedListKey)
        await publishChange()
    }

    public func pin(source: InstalledSource) async {
        await pin(sourceId: source.id)
    }

    public func unpin(source: InstalledSource) async {
        await unpin(sourceId: source.id)
    }

    public func getPinned() -> [InstalledSource] {
        pinnedIDs.compactMap { id in sources.first { $0.id == id } }
    }

    // MARK: - Custom sources

    @discardableResult
    public func createCustomSource(
        kind: CustomSourceKind,
        name: String,
        server: URL? = nil,
        username: String? = nil,
        password: String? = nil
    ) async -> String {
        switch kind {
        case .local:
            let source = makeLocalSource()
            if !hasSourceInstalled(id: source.id) {
                sources.append(source)
                sortSources()
                await publishChange()
            }
            return source.id

        case .komga, .kavita, .suwayomi:
            guard let server else {
                return ""
            }
            let keyPrefix: String = switch kind {
            case .komga: KomgaSourceRunner.sourceKeyPrefix
            case .kavita: KavitaSourceRunner.sourceKeyPrefix
            case .suwayomi: SuwayomiSourceRunner.sourceKeyPrefix
            default: ""
            }
            let nameEncoded = name.lowercased().replacingOccurrences(of: " ", with: "-")
            var key = "\(keyPrefix).\(nameEncoded)"
            var counter = 1
            while hasSourceInstalled(id: key) {
                key = "\(keyPrefix).\(nameEncoded)-\(counter)"
                counter += 1
            }

            let configValues = CustomSourceConfig.KeyNameServer(
                key: key,
                name: name,
                server: server.absoluteString
            )
            let config: CustomSourceConfig = switch kind {
            case .komga: .komga(configValues)
            case .kavita: .kavita(configValues)
            case .suwayomi: .suwayomi(configValues)
            default: .demo
            }

            var serverString = server.absoluteString
            if serverString.last == "/" { serverString.removeLast() }
            await settings.set(serverString, forKey: "\(key).server")
            if username != nil || password != nil {
                await settings.set("logged_in", forKey: "\(key).login")
            }
            if let username {
                await settings.set(username, forKey: "\(key).login.username")
            }
            if let password {
                await settings.set(password, forKey: "\(key).login.password")
            }

            let installed = makeCustomSource(config: config)
            sources.append(installed)
            sortSources()
            await publishChange()
            return key
        }
    }

    public func updateCustomSource(key: String, config: CustomSourceConfig) async {
        guard let idx = sources.firstIndex(where: { $0.id == key }) else { return }
        let installed = makeCustomSource(config: config)
        sources[idx] = installed
        await publishChange()
    }

    // MARK: - Source lists

    @discardableResult
    public func addSourceList(url: URL) async -> Bool {
        guard !sourceListURLs.contains(url) else { return false }
        guard let result = await loadSourceList(url: url) else { return false }
        sourceLists.append(result)
        sourceListURLs.append(url)
        for source in result.sources {
            if let langs = source.languages {
                sourceListLanguages.formUnion(langs)
            } else if let lang = source.lang {
                sourceListLanguages.insert(lang)
            }
        }
        await settings.set(sourceListURLs.map(\.absoluteString), forKey: Self.sourceListsKey)
        await publishChange()
        return true
    }

    public func removeSourceList(url: URL) async {
        sourceLists.removeAll { $0.url == url }
        sourceListURLs.removeAll { $0 == url }
        rebuildSourceListLanguages()
        await settings.set(sourceListURLs.map(\.absoluteString), forKey: Self.sourceListsKey)
        await publishChange()
    }

    public func clearSourceLists() async {
        sourceLists = []
        sourceListURLs = []
        sourceListLanguages = []
        await settings.set([String](), forKey: Self.sourceListsKey)
        await publishChange()
    }

    public func loadSourceLists(reload: Bool = false) async {
        guard reload || sourceLists.isEmpty else { return }
        sourceLists = await withTaskGroup(of: SourceList?.self, returning: [SourceList].self) { group in
            for url in sourceListURLs {
                group.addTask { await self.loadSourceList(url: url) }
            }
            var results: [SourceList] = []
            for await result in group {
                if let result { results.append(result) }
            }
            return results
        }
        rebuildSourceListLanguages()
    }

    public func loadSourceList(url: URL) async -> SourceList? {
        do {
            let response = try await network.data(for: NetworkRequest(url: url, timeout: 15))
            let data = response.data

            if let sourceList = try? JSONDecoder().decode(CodableSourceList.self, from: data) {
                return sourceList.into(url: url)
            }

            // Legacy: array of ExternalSourceInfo, or index.min.json
            if !url.pathExtension.isEmpty,
               var external = try? JSONDecoder().decode([ExternalSourceInfo].self, from: data) {
                for i in external.indices {
                    external[i].sourceURL = url
                }
                return SourceList(url: url, name: "Legacy Source List", sources: external, legacy: true)
            }

            let indexURL = url.appendingPathComponent("index.min.json")
            let indexResponse = try await network.data(for: NetworkRequest(url: indexURL, timeout: 15))
            if var external = try? JSONDecoder().decode([ExternalSourceInfo].self, from: indexResponse.data) {
                for i in external.indices {
                    external[i].sourceURL = url
                }
                return SourceList(url: url, name: "Legacy Source List", sources: external, legacy: true)
            }
            return nil
        } catch {
            return nil
        }
    }

    // MARK: - Reload from disk

    public func reloadSources() async {
        var loaded: [InstalledSource] = []

        // Always offer local if previously present or auto-register
        let dirs = await fileStore.listInstalledDirectories()
        for dir in dirs {
            let id = dir.lastPathComponent
            if let modernSourceLoader, let installed = try? await modernSourceLoader(dir) {
                loaded.append(installed)
                continue
            }
            // Legacy manifest?
            let manifestURL = dir.appendingPathComponent(SourceFileStore.legacyManifestName)
            if FileManager.default.fileExists(atPath: manifestURL.path),
               let data = try? Data(contentsOf: manifestURL),
               let manifest = try? JSONDecoder().decode(SourcePackageManifest.self, from: data) {
                if let legacySourceLoader, let installed = try? await legacySourceLoader(dir, manifest) {
                    loaded.append(installed)
                } else if let installed = try? makeLegacyPlaceholder(at: dir, manifest: manifest) {
                    loaded.append(installed)
                }
                continue
            }
            if let installed = try? makeModernPlaceholder(at: dir, manifest: nil) {
                loaded.append(installed)
            }
            _ = id
        }

        // Re-attach known custom sources from settings keys is app responsibility;
        // callers may call createCustomSource / updateCustomSource after load.

        sources = loaded
        sortSources()
    }

    // MARK: - Private helpers

    private func sortSources() {
        sources.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        sources.sort {
            let lhs = Self.languageCodes.firstIndex(of: $0.languages.count == 1 ? $0.languages[0] : "multi") ?? Int.max
            let rhs = Self.languageCodes.firstIndex(of: $1.languages.count == 1 ? $1.languages[0] : "multi") ?? Int.max
            return lhs < rhs
        }
    }

    private func removeSettings(for sourceId: String) async {
        await settings.removeObjects(withPrefix: sourceId)
    }

    private func publishChange() async {
        await eventBus?.publish(.sourcesChanged)
    }

    private func rebuildSourceListLanguages() {
        var languages = Set<String>()
        for list in sourceLists {
            for source in list.sources {
                if let langs = source.languages {
                    languages.formUnion(langs)
                } else if let lang = source.lang {
                    languages.insert(lang)
                }
            }
        }
        sourceListLanguages = languages
    }

    private func makeLocalSource() -> InstalledSource {
        let runner = LocalSourceRunner(catalog: InMemoryLocalCatalog())
        let descriptor = SourceDescriptor(
            id: LocalSourceRunner.sourceKey,
            name: "Local Files",
            version: 1,
            languages: ["multi"],
            kind: .custom,
            customConfig: .local,
            features: runner.features
        )
        return InstalledSource(descriptor: descriptor, runner: runner)
    }

    private func makeCustomSource(config: CustomSourceConfig) -> InstalledSource {
        switch config {
        case .local:
            return makeLocalSource()
        case .demo:
            let runner = UnimplementedSourceRunner()
            return InstalledSource(
                descriptor: SourceDescriptor(id: "demo", name: "Demo", kind: .custom, customConfig: .demo),
                runner: runner
            )
        case let .komga(c):
            let runner = KomgaSourceRunner(
                sourceKey: c.key,
                name: c.name,
                server: c.server,
                network: network,
                settings: settings
            )
            return InstalledSource(
                descriptor: SourceDescriptor(
                    id: c.key,
                    name: c.name,
                    languages: ["multi"],
                    urls: URL(string: c.server).map { [$0] } ?? [],
                    kind: .custom,
                    customConfig: config,
                    features: runner.features
                ),
                runner: runner
            )
        case let .kavita(c):
            let runner = KavitaSourceRunner(
                sourceKey: c.key,
                name: c.name,
                server: c.server,
                network: network,
                settings: settings
            )
            return InstalledSource(
                descriptor: SourceDescriptor(
                    id: c.key,
                    name: c.name,
                    languages: ["multi"],
                    urls: URL(string: c.server).map { [$0] } ?? [],
                    kind: .custom,
                    customConfig: config,
                    features: runner.features
                ),
                runner: runner
            )
        case let .suwayomi(c):
            let runner = SuwayomiSourceRunner(
                sourceKey: c.key,
                name: c.name,
                server: c.server,
                network: network,
                settings: settings
            )
            return InstalledSource(
                descriptor: SourceDescriptor(
                    id: c.key,
                    name: c.name,
                    languages: ["multi"],
                    urls: URL(string: c.server).map { [$0] } ?? [],
                    kind: .custom,
                    customConfig: config,
                    features: runner.features
                ),
                runner: runner
            )
        }
    }

    private func makeLegacyPlaceholder(at url: URL, manifest: SourcePackageManifest?) throws -> InstalledSource {
        guard let manifest else {
            throw SourceFileStoreError.invalidPackage
        }
        let executor = LegacyWasmExecutor(sourceId: manifest.info.id, packageURL: url)
        let runner = LegacySourceRunnerBridge(executor: executor, manifest: manifest)
        let descriptor = SourceDescriptor(
            id: manifest.info.id,
            name: manifest.info.name,
            version: manifest.info.version,
            languages: [manifest.info.lang],
            urls: (manifest.info.urls ?? [manifest.info.url].compactMap { $0 }).compactMap { URL(string: $0) },
            contentRating: SourceContentRating(rawValue: manifest.info.nsfw ?? 0) ?? .safe,
            kind: .legacy,
            url: url,
            imageURL: url.appendingPathComponent("Icon.png"),
            config: SourceConfig(
                languageSelectType: manifest.languageSelectType == "single" ? .single : .multiple
            ),
            features: runner.features
        )
        return InstalledSource(descriptor: descriptor, runner: runner)
    }

    private func makeModernPlaceholder(at url: URL, manifest: SourcePackageManifest?) throws -> InstalledSource {
        let id = manifest?.info.id ?? url.lastPathComponent
        let name = manifest?.info.name ?? id
        let runner = UnimplementedSourceRunner(message: "Modern interpreter not loaded — inject modernSourceLoader")
        let descriptor = SourceDescriptor(
            id: id,
            name: name,
            version: manifest?.info.version ?? 1,
            languages: [manifest?.info.lang ?? "multi"],
            kind: .modern,
            url: url,
            imageURL: url.appendingPathComponent("Icon.png"),
            features: runner.features
        )
        return InstalledSource(descriptor: descriptor, runner: runner)
    }
}

// MARK: - Unimplemented runner

struct UnimplementedSourceRunner: SourceRunner {
    var message: String = "Unimplemented"
    var features: SourceFeatures = .init()

    func getSearchMangaList(query: String?, page: Int, filters: [FilterValue]) async throws -> MangaPageResult {
        throw SourceError.message(message)
    }

    func getMangaUpdate(manga: MangaEntry, needsDetails: Bool, needsChapters: Bool) async throws -> MangaEntry {
        throw SourceError.message(message)
    }

    func getPageList(manga: MangaEntry, chapter: ChapterEntry) async throws -> [Page] {
        throw SourceError.message(message)
    }
}
