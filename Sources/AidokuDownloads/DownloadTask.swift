//
//  DownloadTask.swift
//  AidokuDownloads
//
//  Performs the actual download operations for one source's queue.
//  Network pages fan out via TaskGroup.
//

import Foundation
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

protocol DownloadTaskDelegate: AnyObject, Sendable {
    func taskCancelled(task: DownloadTask) async
    func taskPaused(task: DownloadTask) async
    func taskFinished(task: DownloadTask) async
    func downloadProgressChanged(download: Download) async
    func downloadFinished(download: Download) async
    func downloadCancelled(download: Download) async
    func downloadFailed(download: Download, message: String) async
}

/// Performs the actual download operations for chapters of a single source.
public actor DownloadTask: Identifiable {
    public let id: String

    private let cache: DownloadCache
    private var downloads: [Download]
    private weak var delegate: DownloadTaskDelegate?

    private let pageProvider: any PageProvider
    private let httpClient: any HTTPClient
    private let archiveWriter: any ArchiveWriter
    private var configuration: DownloadConfiguration

    private var currentPage: Int = 0
    private var failedPages: Int = 0
    private var pages: [DownloadPage] = []

    private(set) var running: Bool = false

    private static let allowedImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "webp", "gif", "heic", "avif"
    ]

    init(
        id: String,
        cache: DownloadCache,
        downloads: [Download],
        pageProvider: any PageProvider,
        httpClient: any HTTPClient,
        archiveWriter: any ArchiveWriter,
        configuration: DownloadConfiguration
    ) {
        self.id = id
        self.cache = cache
        self.downloads = downloads
        self.pageProvider = pageProvider
        self.httpClient = httpClient
        self.archiveWriter = archiveWriter
        self.configuration = configuration
    }

    func setDelegate(_ delegate: DownloadTaskDelegate?) {
        self.delegate = delegate
    }

    func updateConfiguration(_ configuration: DownloadConfiguration) {
        self.configuration = configuration
    }

    func resume() {
        guard !running else { return }
        running = true
        Task {
            await next()
        }
    }

    func pause() async {
        running = false
        for (i, download) in downloads.enumerated()
        where download.status == .queued || download.status == .downloading {
            downloads[i].status = .paused
        }
        await delegate?.taskPaused(task: self)
    }

    func cancel(manga: DownloadMangaIdentifier? = nil, chapter: DownloadChapterIdentifier? = nil) {
        if let chapter {
            guard let index = downloads.firstIndex(where: { $0.chapterIdentifier == chapter }) else { return }
            let wasRunning = running
            running = false
            downloads[index].status = .cancelled
            if index == 0 {
                resetPageState()
            }
            let download = downloads[index]
            Task {
                cache.tmpDirectory(for: chapter).downloads_removeItem()
                await delegate?.downloadCancelled(download: download)
                downloads.removeAll { $0 == download }
                if wasRunning {
                    resume()
                }
            }
        } else if let manga {
            let wasRunning = running
            running = false
            Task {
                var cancelledIndices: [Int] = []
                for i in downloads.indices where downloads[i].mangaIdentifier == manga {
                    if i == 0 {
                        resetPageState()
                    }
                    downloads[i].status = .cancelled
                    await delegate?.downloadCancelled(download: downloads[i])
                    cancelledIndices.append(i)
                }
                for index in cancelledIndices.reversed() {
                    downloads.remove(at: index)
                }
                cache.directory(for: manga)
                    .downloads_contents
                    .filter { $0.lastPathComponent.hasPrefix(".tmp") }
                    .forEach { $0.downloads_removeItem() }
                if wasRunning {
                    resume()
                }
            }
        } else {
            running = false
            var mangaSet: Set<DownloadMangaIdentifier> = []
            for i in downloads.indices {
                downloads[i].status = .cancelled
                mangaSet.insert(downloads[i].mangaIdentifier)
            }
            downloads.removeAll()
            Task {
                for manga in mangaSet {
                    cache.directory(for: manga)
                        .downloads_contents
                        .filter { $0.lastPathComponent.hasPrefix(".tmp") }
                        .forEach { $0.downloads_removeItem() }
                }
                resetPageState()
                await delegate?.taskCancelled(task: self)
            }
        }
    }

    func add(download: Download) {
        guard !downloads.contains(where: { $0 == download }) else { return }
        downloads.append(download)
    }

    func snapshot() -> [Download] {
        downloads
    }

    // MARK: - Pipeline

    private func next() async {
        guard running else { return }

        if downloads.isEmpty {
            running = false
            await delegate?.taskFinished(task: self)
            return
        }

        guard let download = downloads.first else { return }

        let directory = cache.directory(for: download.chapterIdentifier)
        if directory.downloads_exists || cache.cbzURL(for: download.chapterIdentifier).downloads_exists {
            downloads.removeFirst()
            await delegate?.downloadFinished(download: download)
            return await next()
        }

        if download.status != .queued && download.status != .downloading && download.status != .paused {
            downloads.removeFirst()
            await delegate?.downloadCancelled(download: download)
            return await next()
        }

        await downloadChapter(download)
    }

    private struct NetworkPage: Sendable {
        let url: URL
        let context: [String: String]?
        let targetPath: URL
    }

    private func downloadChapter(_ original: Download) async {
        guard running, !downloads.isEmpty, downloads[0] == original else { return }

        downloads[0].status = .downloading
        let download = downloads[0]

        let tmpDirectory = cache.tmpDirectory(for: download.chapterIdentifier)
        tmpDirectory.downloads_createDirectory()

        if pages.isEmpty {
            do {
                pages = try await pageProvider.pages(for: download)
            } catch {
                downloads[0].status = .failed
                let failed = downloads.removeFirst()
                await delegate?.downloadFailed(download: failed, message: String(describing: error))
                resetPageState()
                return await next()
            }
            guard running, downloads.first == download else { return }
            downloads[0].total = pages.count
        }

        var networkPages: [NetworkPage] = []

        for (i, page) in pages.enumerated() {
            let pageNumber = String(format: "%03d", i + 1)
            let targetPath = tmpDirectory.appendingPathComponent(pageNumber)

            switch page.content {
            case .remote(let url, let context):
                networkPages.append(NetworkPage(url: url, context: context, targetPath: targetPath))
            case .data(let data, let fileExtension):
                currentPage += 1
                do {
                    try data.write(to: targetPath.appendingPathExtension(fileExtension))
                } catch {
                    failedPages += 1
                }
            case .text(let text):
                currentPage += 1
                do {
                    try Data(text.utf8).write(to: targetPath.appendingPathExtension("txt"))
                } catch {
                    failedPages += 1
                }
            case .base64(let string, let fileExtension):
                currentPage += 1
                if let data = Data(base64Encoded: string) {
                    do {
                        try data.write(to: targetPath.appendingPathExtension(fileExtension))
                    } catch {
                        failedPages += 1
                    }
                } else {
                    failedPages += 1
                }
            }

            if page.hasDescription {
                var description = page.description
                if description == nil {
                    description = try? await pageProvider.pageDescription(for: page, download: download)
                }
                if let description {
                    try? Data(description.utf8).write(to: targetPath.appendingPathExtension("desc.txt"))
                }
            }
        }

        // Emit progress for inline pages already written.
        if !networkPages.isEmpty || currentPage > 0 {
            if let idx = downloads.firstIndex(where: { $0.chapterIdentifier == download.chapterIdentifier }) {
                downloads[idx].progress = currentPage
                await delegate?.downloadProgressChanged(download: downloads[idx])
            }
        }

        if configuration.parallel {
            await withTaskGroup(of: (Data?, URL?).self) { taskGroup in
                let groupSize = max(1, min(configuration.maxConcurrentPages, 5))
                for pageGroup in networkPages.downloads_chunked(into: groupSize) {
                    for page in pageGroup {
                        taskGroup.addTask {
                            await self.downloadNetworkPage(page, tmpDirectory: tmpDirectory)
                        }
                    }
                    for await (data, path) in taskGroup {
                        guard tmpDirectory.downloads_exists else { return }
                        if let data, let path {
                            try? data.write(to: path)
                        }
                        await self.incrementProgress(
                            for: download.chapterIdentifier,
                            failed: data == nil
                        )
                    }
                }
            }
        } else {
            for page in networkPages {
                let (data, path) = await downloadNetworkPage(page, tmpDirectory: tmpDirectory)
                guard tmpDirectory.downloads_exists else { return }
                if let data, let path {
                    try? data.write(to: path)
                }
                await incrementProgress(for: download.chapterIdentifier, failed: data == nil)
            }
        }

        // Chapters with only inline pages (no network) finish here.
        if networkPages.isEmpty && currentPage == pages.count {
            await handleChapterDownloadFinish(download: download)
        }
    }

    private func downloadNetworkPage(
        _ page: NetworkPage,
        tmpDirectory: URL
    ) async -> (Data?, URL?) {
        let request = await pageProvider.modifiedImageRequest(url: page.url, context: page.context)
        let result = await fetchPageData(for: request, tmpDirectory: tmpDirectory)

        if let data = result?.0 {
            // `try?` already flattens the optional return of `processImageData`
            // (`Data?` + throw → `Data?`), so a second `if let` is invalid.
            if let processed = try? await pageProvider.processImageData(
                data,
                url: page.url,
                context: page.context
            ) {
                return (processed, page.targetPath.appendingPathExtension("png"))
            }
            let ext = guessFileExtension(response: result?.1, defaultValue: "png")
            return (data, page.targetPath.appendingPathExtension(ext))
        }
        return (nil, nil)
    }

    private func fetchPageData(
        for urlRequest: URLRequest,
        tmpDirectory: URL
    ) async -> (Data, URLResponse)? {
        var attempt = 0
        while true {
            let result: (Data, URLResponse)?
            do {
                result = try await httpClient.data(for: urlRequest)
            } catch {
                result = nil
            }

            if let result, isSuccessResponse(result.1) {
                return result
            }

            let statusCode = (result?.1 as? HTTPURLResponse)?.statusCode
            let isRetryable = statusCode.map(isRetryableStatus) ?? true

            guard isRetryable, attempt < configuration.maxPageRetries else {
                return nil
            }

            let delay: TimeInterval
            if let retryAfter = retryDelay(from: result?.1) {
                delay = retryAfter
            } else {
                delay = backoffDelay(forAttempt: attempt)
            }

            guard tmpDirectory.downloads_exists else { return nil }
            do {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            } catch {
                return nil
            }
            guard tmpDirectory.downloads_exists else { return nil }

            attempt += 1
        }
    }

    private func incrementProgress(for id: DownloadChapterIdentifier, failed: Bool = false) async {
        guard let downloadIndex = downloads.firstIndex(where: { $0.chapterIdentifier == id }) else {
            return
        }
        currentPage += 1
        downloads[downloadIndex].progress = currentPage
        let download = downloads[downloadIndex]
        await delegate?.downloadProgressChanged(download: download)
        if failed {
            failedPages += 1
        }
        if currentPage == pages.count {
            await handleChapterDownloadFinish(download: download)
        }
    }

    private func handleChapterDownloadFinish(download: Download) async {
        let tmpDirectory = cache.tmpDirectory(for: download.chapterIdentifier)

        if pages.isEmpty || failedPages == pages.count {
            tmpDirectory.downloads_removeItem()
            if let downloadIndex = downloads.firstIndex(where: { $0 == download }) {
                downloads[downloadIndex].status = .failed
                let failed = downloads.remove(at: downloadIndex)
                await delegate?.downloadFailed(download: failed, message: "All pages failed")
            }
        } else {
            do {
                // Minimal ComicInfo.xml so offline readers have titles.
                writeComicInfo(download: download, to: tmpDirectory)

                let directory = cache.directory(for: download.chapterIdentifier)
                if directory.downloads_exists {
                    directory.downloads_removeItem()
                }
                try FileManager.default.moveItem(at: tmpDirectory, to: directory)

                if configuration.compress {
                    let cbz = directory.appendingPathExtension("cbz")
                    try archiveWriter.zipItem(at: directory, to: cbz)
                    directory.downloads_removeItem()
                }

                // Best-effort cover download.
                let mangaDirectory = cache.directory(for: download.mangaIdentifier)
                let coverPath = mangaDirectory.appendingPathComponent("cover.png")
                if !coverPath.downloads_exists, let cover = download.manga.cover, let coverURL = URL(string: cover) {
                    let request = await pageProvider.modifiedImageRequest(url: coverURL, context: nil)
                    if let (data, response) = try? await httpClient.data(for: request), isSuccessResponse(response) {
                        try? data.write(to: coverPath)
                    }
                }

                await cache.add(chapter: download.chapterIdentifier)
            } catch {
                // Leave tmp dir for inspection; mark failed.
                if let downloadIndex = downloads.firstIndex(where: { $0 == download }) {
                    downloads[downloadIndex].status = .failed
                    let failed = downloads.remove(at: downloadIndex)
                    await delegate?.downloadFailed(download: failed, message: String(describing: error))
                    resetPageState()
                    return await next()
                }
            }

            if let downloadIndex = downloads.firstIndex(where: { $0 == download }) {
                downloads[downloadIndex].status = .finished
                downloads.remove(at: downloadIndex)
                await delegate?.downloadFinished(download: download)
            }
        }

        resetPageState()
        await next()
    }

    private func writeComicInfo(download: Download, to directory: URL) {
        var lines = [
            "<?xml version=\"1.0\" encoding=\"UTF-8\"?>",
            "<ComicInfo>",
        ]
        if let title = download.chapter.title {
            lines.append("  <Title>\(xmlEscape(title))</Title>")
        }
        lines.append("  <Series>\(xmlEscape(download.manga.title))</Series>")
        if let number = download.chapter.chapterNumber {
            lines.append("  <Number>\(number)</Number>")
        }
        if let volume = download.chapter.volumeNumber {
            lines.append("  <Volume>\(Int(volume))</Volume>")
        }
        let notesPayload = "!AIDOKUDATA{\"sourceKey\":\"\(download.manga.sourceKey)\",\"mangaKey\":\"\(download.manga.key)\",\"chapterKey\":\"\(download.chapter.key)\"}"
        lines.append("  <Notes>\(xmlEscape(notesPayload))</Notes>")
        lines.append("</ComicInfo>")
        let xml = lines.joined(separator: "\n") + "\n"
        try? Data(xml.utf8).write(to: directory.appendingPathComponent("ComicInfo.xml"))
    }

    private func xmlEscape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private func resetPageState() {
        pages = []
        currentPage = 0
        failedPages = 0
    }

    // MARK: - HTTP helpers

    private nonisolated func isSuccessResponse(_ response: URLResponse?) -> Bool {
        guard let httpResponse = response as? HTTPURLResponse else { return true }
        return (200..<300).contains(httpResponse.statusCode)
    }

    private nonisolated func isRetryableStatus(_ statusCode: Int) -> Bool {
        statusCode == 429 || (500...599).contains(statusCode)
    }

    private func backoffDelay(forAttempt attempt: Int) -> TimeInterval {
        min(
            configuration.maxRetryDelay,
            configuration.retryBaseDelay * pow(2, Double(attempt))
        )
    }

    private nonisolated func retryDelay(from response: URLResponse?) -> TimeInterval? {
        guard
            let httpResponse = response as? HTTPURLResponse,
            let value = httpResponse.value(forHTTPHeaderField: "Retry-After")?
                .trimmingCharacters(in: .whitespaces),
            !value.isEmpty
        else {
            return nil
        }

        if let seconds = TimeInterval(value) {
            return max(0, seconds)
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        if let date = formatter.date(from: value) {
            return max(0, date.timeIntervalSinceNow)
        }
        return nil
    }

    private nonisolated func guessFileExtension(response: URLResponse?, defaultValue: String) -> String {
        if
            let suggestedFilename = response?.suggestedFilename,
            !suggestedFilename.isEmpty,
            let pathExtension = URL(string: suggestedFilename)?.pathExtension,
            Self.allowedImageExtensions.contains(pathExtension.lowercased())
        {
            return pathExtension
        }
        #if canImport(UniformTypeIdentifiers)
        if
            let mimeType = response?.mimeType,
            let type = UTType(mimeType: mimeType),
            let pathExtension = type.preferredFilenameExtension,
            Self.allowedImageExtensions.contains(pathExtension)
        {
            return pathExtension
        }
        #else
        if let mimeType = response?.mimeType?.lowercased() {
            switch mimeType {
            case "image/jpeg", "image/jpg": return "jpg"
            case "image/png": return "png"
            case "image/webp": return "webp"
            case "image/gif": return "gif"
            case "image/heic": return "heic"
            case "image/avif": return "avif"
            default: break
            }
        }
        #endif
        return defaultValue
    }
}
