//
//  ComicInfo.swift
//  AidokuDomain
//
//  ComicInfo.xml v2.0 — pure Foundation (XMLParser).
//  https://github.com/anansi-project/comicinfo/blob/main/schema/v2.0/ComicInfo.xsd
//

import Foundation

public struct ComicInfo: Hashable, Codable, Sendable {
    public var title: String?
    public var series: String?
    public var number: String?
    public var count: Int?
    public var volume: Int?
    public var summary: String?
    public var notes: String?
    public var year: Int?
    public var month: Int?
    public var day: Int?
    public var writer: String?
    public var penciller: String?
    public var translator: String?
    public var genre: String?
    public var tags: String?
    public var web: String?
    public var languageIso: String?
    public var manga: MangaFlag?
    public var ageRating: AgeRating?

    public enum AgeRating: String, Codable, Sendable, Hashable {
        case unknown = "Unknown"
        case everyone = "Everyone"
        case m15Plus = "MA15+"
        case r18Plus = "R18+"
    }

    public enum MangaFlag: String, Codable, Sendable, Hashable {
        case unknown = "Unknown"
        case no = "No"
        case yes = "Yes"
        case yesAndRightToLeft = "YesAndRightToLeft"
    }

    /// Aidoku-specific payload embedded after `!AIDOKUDATA` in `notes`.
    public struct AidokuNotesData: Codable, Hashable, Sendable {
        public static let prefix = "!AIDOKUDATA"

        public var sourceKey: String?
        public var mangaKey: String?
        public var chapterKey: String?

        public init(sourceKey: String? = nil, mangaKey: String? = nil, chapterKey: String? = nil) {
            self.sourceKey = sourceKey
            self.mangaKey = mangaKey
            self.chapterKey = chapterKey
        }
    }

    public init(
        title: String? = nil,
        series: String? = nil,
        number: String? = nil,
        count: Int? = nil,
        volume: Int? = nil,
        summary: String? = nil,
        notes: String? = nil,
        year: Int? = nil,
        month: Int? = nil,
        day: Int? = nil,
        writer: String? = nil,
        penciller: String? = nil,
        translator: String? = nil,
        genre: String? = nil,
        tags: String? = nil,
        web: String? = nil,
        languageIso: String? = nil,
        manga: MangaFlag? = nil,
        ageRating: AgeRating? = nil
    ) {
        self.title = title
        self.series = series
        self.number = number
        self.count = count
        self.volume = volume
        self.summary = summary
        self.notes = notes
        self.year = year
        self.month = month
        self.day = day
        self.writer = writer
        self.penciller = penciller
        self.translator = translator
        self.genre = genre
        self.tags = tags
        self.web = web
        self.languageIso = languageIso
        self.manga = manga
        self.ageRating = ageRating
    }
}

// MARK: - Notes payload

extension ComicInfo {
    public func extraData() -> AidokuNotesData? {
        guard let notes, notes.hasPrefix(AidokuNotesData.prefix) else { return nil }
        return try? JSONDecoder().decode(
            AidokuNotesData.self,
            from: Data(notes.dropFirst(AidokuNotesData.prefix.count).utf8)
        )
    }

    public static func makeNotes(from data: AidokuNotesData) -> String? {
        guard let encoded = try? JSONEncoder().encode(data),
              let json = String(data: encoded, encoding: .utf8)
        else { return nil }
        return AidokuNotesData.prefix + json
    }
}

// MARK: - From domain DTOs

extension ComicInfo {
    public static func load(manga: MangaDTO, chapter: ChapterDTO, calendar: Calendar = .current) -> ComicInfo {
        let dateComponents = chapter.dateUploaded.flatMap {
            calendar.dateComponents([.year, .month, .day], from: $0)
        }
        return ComicInfo(
            title: chapter.title,
            series: manga.title,
            number: chapter.chapterNumber.map { String(format: "%g", $0) },
            count: nil,
            volume: chapter.volumeNumber.map { Int($0) },
            summary: manga.description,
            notes: makeNotes(from: AidokuNotesData(
                sourceKey: manga.sourceKey,
                mangaKey: manga.mangaKey,
                chapterKey: chapter.chapterKey
            )),
            year: dateComponents?.year,
            month: dateComponents?.month,
            day: dateComponents?.day,
            writer: manga.author,
            penciller: manga.artist,
            translator: chapter.scanlator,
            genre: nil,
            tags: manga.tags.isEmpty ? nil : manga.tags.joined(separator: ", "),
            web: manga.url,
            languageIso: chapter.language,
            manga: {
                switch manga.viewer {
                case .rtl: .yesAndRightToLeft
                case .unknown: nil
                default: .no
                }
            }(),
            ageRating: {
                switch manga.contentRating {
                case .safe: .everyone
                case .suggestive: .m15Plus
                case .nsfw: .r18Plus
                }
            }()
        )
    }

    public func toMangaDTO(fallback: MangaDTO? = nil) -> MangaDTO? {
        guard
            let extra = extraData(),
            let sourceKey = extra.sourceKey,
            let key = extra.mangaKey
        else { return nil }
        let base = fallback ?? MangaDTO(id: MangaID(sourceKey: sourceKey, mangaKey: key), title: series ?? "")
        return applying(to: base)
    }

    public func toChapterDTO(fallback: ChapterDTO? = nil) -> ChapterDTO? {
        guard let extra = extraData(), let key = extra.chapterKey else { return nil }
        let mangaID: MangaID
        if let sourceKey = extra.sourceKey, let mangaKey = extra.mangaKey {
            mangaID = MangaID(sourceKey: sourceKey, mangaKey: mangaKey)
        } else if let fallback {
            mangaID = fallback.mangaID
        } else {
            return nil
        }
        let base = fallback ?? ChapterDTO(id: ChapterID(mangaID: mangaID, chapterKey: key))
        return applying(to: base)
    }

    public func applying(to manga: MangaDTO) -> MangaDTO {
        var result = manga
        if let series, !series.isEmpty { result.title = series }
        let authors = writer?.splitCommaSeparated()
        let artists = penciller?.splitCommaSeparated()
        if let authors, !authors.isEmpty { result.author = authors.joined(separator: ", ") }
        if let artists, !artists.isEmpty { result.artist = artists.joined(separator: ", ") }
        if let summary { result.description = summary }
        if let web, let first = web.split(separator: " ", maxSplits: 1).first {
            result.url = String(first)
        }
        let genreTags = genre?.splitCommaSeparated() ?? []
        let tagTags = tags?.splitCommaSeparated() ?? []
        let combined = genreTags + tagTags
        if !combined.isEmpty { result.tags = combined }
        switch ageRating {
        case .everyone: result.contentRating = .safe
        case .m15Plus: result.contentRating = .suggestive
        case .r18Plus: result.contentRating = .nsfw
        default: break
        }
        if self.manga == .yesAndRightToLeft {
            result.viewer = .rtl
        }
        return result
    }

    public func applying(to chapter: ChapterDTO, calendar: Calendar = .current) -> ChapterDTO {
        var result = chapter
        if let title { result.title = title }
        if let number, let f = Float(number) { result.chapterNumber = f }
        if let volume { result.volumeNumber = Float(volume) }
        if let languageIso { result.language = languageIso }
        if let translator {
            result.scanlators = translator.splitCommaSeparated()
        }
        if let web, let first = web.split(separator: " ", maxSplits: 1).first {
            result.url = String(first)
        }
        if let day, let month, let year {
            var components = DateComponents()
            components.year = year
            components.month = month
            components.day = day
            if let date = calendar.date(from: components) {
                result.dateUploaded = date
            }
        }
        return result
    }
}

// MARK: - XML

extension ComicInfo {
    public static func load(xmlString: String) -> ComicInfo? {
        guard let data = xmlString.data(using: .utf8) else { return nil }

        final class ComicInfoParserDelegate: NSObject, XMLParserDelegate, @unchecked Sendable {
            var currentValue = ""
            var title: String?
            var series: String?
            var number: String?
            var count: Int?
            var volume: Int?
            var summary: String?
            var notes: String?
            var year: Int?
            var month: Int?
            var day: Int?
            var writer: String?
            var penciller: String?
            var translator: String?
            var genre: String?
            var tags: String?
            var web: String?
            var languageIso: String?
            var manga: ComicInfo.MangaFlag?
            var ageRating: ComicInfo.AgeRating?

            func parser(
                _ parser: XMLParser,
                didStartElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]
            ) {
                currentValue = ""
            }

            func parser(_ parser: XMLParser, foundCharacters string: String) {
                currentValue += string
            }

            func parser(
                _ parser: XMLParser,
                didEndElement elementName: String,
                namespaceURI: String?,
                qualifiedName qName: String?
            ) {
                let value = currentValue.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !value.isEmpty else { return }
                switch elementName {
                case "Title": title = value
                case "Series": series = value
                case "Number": number = value
                case "Count": count = Int(value)
                case "Volume": volume = Int(value)
                case "Summary": summary = value
                case "Notes": notes = value
                case "Year": year = Int(value)
                case "Month": month = Int(value)
                case "Day": day = Int(value)
                case "Writer": writer = value
                case "Penciller": penciller = value
                case "Translator": translator = value
                case "Genre": genre = value
                case "Tags": tags = value
                case "Web": web = value
                case "LanguageISO": languageIso = value
                case "Manga": manga = ComicInfo.MangaFlag(rawValue: value)
                case "AgeRating": ageRating = ComicInfo.AgeRating(rawValue: value)
                default: break
                }
                currentValue = ""
            }
        }

        let delegate = ComicInfoParserDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { return nil }

        return ComicInfo(
            title: delegate.title,
            series: delegate.series,
            number: delegate.number,
            count: delegate.count,
            volume: delegate.volume,
            summary: delegate.summary,
            notes: delegate.notes,
            year: delegate.year,
            month: delegate.month,
            day: delegate.day,
            writer: delegate.writer,
            penciller: delegate.penciller,
            translator: delegate.translator,
            genre: delegate.genre,
            tags: delegate.tags,
            web: delegate.web,
            languageIso: delegate.languageIso,
            manga: delegate.manga,
            ageRating: delegate.ageRating
        )
    }

    public func export() -> String {
        func xmlEscape(_ string: String) -> String {
            var escaped = string
            escaped = escaped.replacingOccurrences(of: "&", with: "&amp;")
            escaped = escaped.replacingOccurrences(of: "<", with: "&lt;")
            escaped = escaped.replacingOccurrences(of: ">", with: "&gt;")
            escaped = escaped.replacingOccurrences(of: "\"", with: "&quot;")
            escaped = escaped.replacingOccurrences(of: "'", with: "&apos;")
            return escaped
        }

        func xmlElement(_ name: String, _ value: String?) -> String {
            guard let value, !value.isEmpty else { return "" }
            return "    <\(name)>\(xmlEscape(value))</\(name)>\n"
        }

        func xmlElementInt(_ name: String, _ value: Int?) -> String {
            guard let value else { return "" }
            return "    <\(name)>\(value)</\(name)>\n"
        }

        var xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<ComicInfo>\n"
        xml += xmlElement("Title", title)
        xml += xmlElement("Series", series)
        xml += xmlElement("Number", number)
        xml += xmlElementInt("Count", count)
        xml += xmlElementInt("Volume", volume)
        xml += xmlElement("Summary", summary)
        xml += xmlElement("Notes", notes)
        xml += xmlElementInt("Year", year)
        xml += xmlElementInt("Month", month)
        xml += xmlElementInt("Day", day)
        xml += xmlElement("Writer", writer)
        xml += xmlElement("Penciller", penciller)
        xml += xmlElement("Translator", translator)
        xml += xmlElement("Genre", genre)
        xml += xmlElement("Tags", tags)
        xml += xmlElement("Web", web)
        xml += xmlElement("LanguageISO", languageIso)
        xml += xmlElement("Manga", manga?.rawValue)
        xml += xmlElement("AgeRating", ageRating?.rawValue)
        xml += "</ComicInfo>\n"
        return xml
    }
}
