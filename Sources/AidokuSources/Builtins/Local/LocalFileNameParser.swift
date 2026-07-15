//
//  LocalFileNameParser.swift
//  AidokuSources
//
//  Port of Shared/Sources/Local/LocalFileNameParser.swift (Kavita-based).
//

import Foundation

// https://github.com/Kareadita/Kavita/blob/develop/API/Services/Tasks/Scanner/Parser/Parser.cs#L777
public enum LocalFileNameParser {
    public static func parseMangaSeries(from filename: String) -> String {
        let (series, _) = firstMatchGroup(mangaSeriesPatterns, in: filename, groupName: "Series")
        if let series {
            return cleanTitle(series)
        }
        return ""
    }

    public static func parseMangaVolume(from filename: String) -> String {
        let cleaned = removeDuplicateVolumeIfExists(filename)
        let (volume, hasPart) = firstMatchGroup(mangaVolumePatterns, in: cleaned, groupName: "Volume")
        if let volume {
            return formatValue(volume, hasPart: hasPart)
        }
        return ""
    }

    public static func parseMangaChapter(from filename: String) -> String {
        let cleaned = removeDuplicateChapterIfExists(filename)
        let (chapter, hasPart) = firstMatchGroup(mangaChapterPatterns, in: cleaned, groupName: "Chapter")
        if let chapter {
            return formatValue(chapter, hasPart: hasPart)
        }
        return ""
    }

    public static func getMangaVolumeNumber(from filename: String) -> Float? {
        let string = parseMangaVolume(from: filename)
        guard !string.isEmpty else { return nil }
        if let rangeIndex = string.firstIndex(of: "-") {
            return Float(String(string[..<rangeIndex]))
        }
        return Float(string)
    }

    public static func getMangaChapterNumber(from filename: String) -> Float? {
        let string = parseMangaChapter(from: filename)
        guard !string.isEmpty else { return nil }
        if let rangeIndex = string.firstIndex(of: "-") {
            return Float(String(string[..<rangeIndex]))
        }
        return Float(string)
    }
}

// MARK: - Regex Patterns
extension LocalFileNameParser {
    private static let mangaSeriesPatterns: [String] = [
        #"(?<Series>.+?)(เล่ม|เล่มที่)(\s)?(\.?)(\s|_)?(?<Volume>\d+(\-\d+)?(\.\d+)?)"#,
        #"(?<Series>.+?)Том(а?)(\.?)(\s|_)?(?<Volume>\d+(?:(\-)\d+)?)"#,
        #"(?<Series>.+?)(\s|_)?(?<Volume>\d+(?:(\-)\d+)?)(\s|_)Том(а?)"#,
        #"(?<Series>.+?)(?!Том)(?<!Том\.)\s\d+(\s|_)?(?<Chapter>\d+(?:\.\d+|-\d+)?)(\s|_)(Глава|глава|Главы|Глава)"#,
        #"(?<Series>.+?)(Глава|глава|Главы|Глава)(\.?)(\s|_)?(?<Chapter>\d+(?:.\d+|-\d+)?)"#,
        #"(?<Series>.*)(\b|_|-|\s)(?:sp)\d"#,
        #"(?<Series>.+?)(\s|_|-)+(?:Vol(ume|\.)?(\s|_|-)+\d+)(\s|_|-)+(?:(Ch|Chapter|Ch)\.?)(\s|_|-)+(?<Chapter>\d+)"#,
        #"^(?<Series>.+?)(?:\s*|_|\-\s*)+(?:Ch(?:apter|\.|)\s*\d+(?:\.\d+)?(?:\s*|_|\-\s*)+)?Vol(?:ume|\.|)\s*(?:\d+|tbd)(?:\s|_|\-\s*).+"#,
        #"(?<Series>.*)(\b|_)v(?<Volume>\d+-?\d*)(\s|_|-)"#,
        #"(?<Series>.+?)( - )(?:v|vo|c|chapters|tome|t|ch)\d"#,
        #"(?<Series>.*)(?:, Chapter )(?<Chapter>\d+)"#,
        #"(?<Series>.+?)(\s|_|-)(?!Vol)(\s|_|-)((?:Chapter)|(?:Ch\.))(\s|_|-)(?<Chapter>\d+)"#,
        #"(?<Series>.+?):? (\b|_|-)(vol|tome)\.?(\s|-|_)?\d+"#,
        #"(?<Series>.+?):?(\s|\b|_|-)Chapter(\s|\b|_|-)\d+(\s|\b|_|-)(vol)(ume)"#,
        #"(?<Series>.+?):? (\b|_|-)(t\d+|tome(\b|_)\d+)"#,
        #"(?<Series>.+?):? (\b|_|-)(vol)(ume)"#,
        #"(?<Series>.*?)(?<!\()\bc\d+\b"#,
        #"(?<Series>.*)(?: _|-|\[|\()\s?(vol(ume)?|tome|t\d+)"#,
        #"^(?<Series>(?!Vol).+?)(?:(ch(apter|\.)(\b|_|-|\s))|sp)\d"#,
        #"(?<Series>.*) (\b|_|-)(v|ch\.?|c|s)\d+"#,
        #"(?<Series>.*)\s+(?<Chapter>\d+)\s+(?:\(\d{4}\))\s"#,
        #"(?<Series>.*) (-)?(?<Chapter>\d+(?:.\d+|-\d+)?) \(\d{4}\)"#,
        #"(?<Series>.*)(\s|_)(?:Episode|Ep\.?)(\s|_)(?<Chapter>\d+(?:.\d+|-\d+)?)"#,
        #"(?<Series>.*)\(\d"#,
        #"(?<Series>.*)(\s|_)\((c\s|ch\s|chapter\s)"#,
        #"(?<Series>.+?)(\s|_|\-)+?chapters(\s|_|\-)+?\d+(\s|_|\-)+?"#,
        #"(?<Series>.+?)(\s|_|\-)+?\d+(\s|_|\-)\("#,
        #"(?<Series>.*)(v|s)\d+(-\d+)?(_|\s)"#,
        #"(?<Series>.*)(v|s)\d+(-\d+)?"#,
        #"(?<Series>.*)(_)(v|vo|c|volume)( |_)\d+"#,
        #"(?<Series>.*)( |_)(vol\d+)?( |_)(?:Chp\.? ?\d+)"#,
        #"(?<Series>.*)( |_)(?:Chp.? ?\d+)"#,
        #"^(?!Vol)(?<Series>.*)( |_)Chapter( |_)(\d+)"#,
        #"^(?!vol)(?<Series>.*)( |_)(chapters( |_)?)\d+-?\d*"#,
        #"^(?!Vol\.?)(?<Series>.*)( |_|-)(?<!-)(episode|chapter|(ch\.?) ?)\d+-?\d*"#,
        #"^(?!Vol)(?<Series>.*)ch\d+-?\d?"#,
        #"(?<Series>.*)( ?- ?)Ch\.\d+-?\d*"#,
        #"^(?!Vol)(?!Chapter)(?<Series>.+?)(-|_|\s|#)\d+(-\d+)?(권|화|話)"#,
        #"^(?!Vol)(?!Chapter)(?<Series>.+?)(-|_|\s|#)\d+(-\d+)?"#,
        #"^(?!Vol\.?)(?!Chapter)(?<Series>.+?)(\s|_|-)(?<!-)(ch|chapter)?\.?\d+-?\d*"#,
        #"^(?!Vol)(?<Series>.*)( |_|-)(ch?)\d+"#,
        #"(?<Series>.+?)第(?<Volume>\d+(?:(\-)\d+)?)巻"#,
    ]

    private static let mangaVolumePatterns: [String] = [
        #"(เล่ม|เล่มที่)(\s)?(\.?)(\s|_)?(?<Volume>\d+(\-\d+)?(\.\d+)?)"#,
        #"(?<Series>.*)(\b|_)(v|tome(\s|_)?|t)(?<Volume>\d+-?\d+)(\s|_)"#,
        #"^(?<Series>.+?)(\s*Chapter\s*\d+)?(\s|_|\-\s)+((Vol(ume)?|tome)\.?(\s|_)?)(?<Volume>\d+(\.\d+)?)(.+?|$)"#,
        #"(?<Series>.*)(\b|_)(?!\[)v(?<Volume>\d+(\.\d)?(-\d+(\.\d)?)?)(?!\])(\b|_)"#,
        #"(?<Series>.*)(\b|_)(vol\.? ?)(?<Volume>\d+(\.\d)?(-\d+)?(\.\d)?)"#,
        #"(vol\.? ?)(?<Volume>\d+(\.\d)?)"#,
        #"((volume|tome)\s)(?<Volume>\d+(\.\d)?)"#,
        #"(?<Series>.*)(\b|_)((S|T)(?<Volume>\d+)(\b|_))"#,
        #"(vol_)(?<Volume>\d+(\.\d)?)"#,
        #"第(?<Volume>\d+)(卷|册)"#,
        #"(卷|册)(?<Volume>\d+)"#,
        #"제?(?<Volume>\d+(\.\d+)?)(권|화|장)"#,
        #"시즌(?<Volume>\d+(\-\d+)?)"#,
        #"(?<Volume>\d+(\-|~)?\d+?)시즌"#,
        #"시즌(?<Volume>\d+(\-|~)?\d+?)"#,
        #"(?<Volume>\d+(?:(\-)\d+)?)巻"#,
        #"Том(а?)(\.?)(\s|_)?(?<Volume>\d+(?:(\-)\d+)?)"#,
        #"(\s|_)?(?<Volume>\d+(?:(\-)\d+)?)(\s|_)Том(а?)"#,
    ]

    private static let mangaChapterPatterns: [String] = [
        #"(?<Volume>((เล่ม|เล่มที่))?(\s|_)?\.?\d+)(\s|_)(บทที่|ตอนที่)\.?(\s|_)?(?<Chapter>\d+)"#,
        #"(\b|_)(c|ch)(\.?\s?)(?<Chapter>(\d+(\.\d)?)(-c?\d+(\.\d)?)?)"#,
        #"v\d+\.(\s|_)(?<Chapter>\d+(?:.\d+|-\d+)?)"#,
        #"^(?<Series>.*)(?: |_)#(?<Chapter>\d+)"#,
        #"^(?!Vol)(?<Series>.*)\s?(?<!vol\. )\sChapter\s(?<Chapter>\d+(?:\.?[\d-]+)?)"#,
        #"(Глава|глава|Главы|Глава)(\.?)(\s|_)?(?<Chapter>\d+(?:.\d+|-\d+)?)"#,
        #"^(?<Series>.+?)(?<!Vol)(?<!Vol.)(?<!Volume)\s(\d\s)?(?<Chapter>\d+(?:\.\d+|-\d+)?)(?:\s\(\d{4}\))?(\b|_|-)"#,
        #"(?<Series>.*)\sS(?<Volume>\d+)\s(?<Chapter>\d+(?:.\d+|-\d+)?)"#,
        #"^((?!v|vo|vol|Volume).)*(\s|_)(?<Chapter>\.?\d+(?:.\d+|-\d+)?)(?<Part>b)?(\s|_|\[|\()"#,
        #"Chapter(?<Chapter>\d+(-\d+)?)"#,
        #"(?<Series>.*)(\s|_)(vol\d+)?(\s|_)Chp\.? ?(?<Chapter>\d+)"#,
        #"(?<Volume>((vol|volume|v))?(\s|_)?\.?\d+)(\s|_)(Chp|Chapter)\.?(\s|_)?(?<Chapter>\d+)"#,
        #"第(?<Chapter>\d+)话"#,
        #"제?(?<Chapter>\d+\.?\d+)(회|화|장)"#,
        #"第?(?<Chapter>\d+(?:\.\d+|-\d+)?)話"#,
        #"(?!Том)(?<!Том\.)\s\d+(\s|_)?(?<Chapter>\d+(?:\.\d+|-\d+)?)(\s|_)(Глава|глава|Главы|Глава)"#,
    ]

    private static let duplicateVolumeRegex = regex(#"(?i)(vol\.?|volume|v)(\s|_)*\d+.*?(vol\.?|volume|v)(\s|_)*\d+"#)
    private static let duplicateChapterRegex = regex(#"(?i)(ch\.?|chapter|c)(\s|_)*\d+.*?(ch\.?|chapter|c)(\s|_)*\d+"#)
    private static let volumeRangeRegex = regex(#"(vol\.?|v)(\s|_)?\d+(\.\d+)?-(vol\.?|v)(\s|_)?\d+(\.\d+)?"#)
    private static let chapterRangeRegex = regex(#"(ch\.?|c)(\s|_)?\d+(\.\d+)?-(ch\.?|c)(\s|_)?\d+(\.\d+)?"#)
    private static let volumeNumberRegex = regex(#"(vol\.?|volume|v)(\s|_)*(?<Volume>\d+(\.\d+)?(-\d+(\.\d+)?)?)"#)
    private static let chapterNumberRegex = regex(#"(ch\.?|chapter|c)(\s|_)*(?<Chapter>\d+(\.\d+)?(-\d+(\.\d+)?)?)"#)
    private static let mangaEditionRegex = regex(#"\b(?:Omnibus(?:\s?Edition)?|Uncensored)\b"#)
    private static let cleanupRegex = regex(#"(?:\([^()]*\)|\[[^\[\]]*\]|\{[^\{\}]*\}|\{Complete\})"#)
    private static let emptySpaceRegex = regex(#"\s{2,}"#)
}

// MARK: - Helpers
extension LocalFileNameParser {
    private static func firstMatchGroup(_ patterns: [String], in text: String, groupName: String) -> (String?, hasPart: Bool) {
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let matches = regex.matches(in: text, range: text.nsRange)
                for match in matches {
                    if let range = Range(match.range(withName: groupName), in: text), !range.isEmpty {
                        let value = String(text[range])
                        let hasPart = match.range(withName: "Part").location != NSNotFound
                        return (value, hasPart)
                    }
                }
            }
        }
        return (nil, false)
    }

    private static func formatValue(_ value: String, hasPart: Bool) -> String {
        if !value.contains("-") {
            return removeLeadingZeroes(hasPart ? addChapterPart(value) : value)
        }

        let tokens = value.components(separatedBy: "-")
        let from = removeLeadingZeroes(tokens[0])

        guard tokens.count == 2 else { return from }

        var to = tokens[1]
        if to.lowercased().hasPrefix("c") {
            to = String(to.dropFirst())
        }
        to = removeLeadingZeroes(hasPart ? addChapterPart(to) : to)
        return "\(from)-\(to)"
    }

    private static func cleanTitle(_ title: String, isComic: Bool = false) -> String {
        var result = title
        result = result.replacingOccurrences(of: "_", with: " ")
        result = removeEditionTagHolders(result)
        result = result.trimmingCharacters(in: ["\0", "\t", "\r", " ", "-", ","])
        result = emptySpaceRegex.stringByReplacingMatches(in: result, range: result.nsRange, withTemplate: " ")
        return result
    }

    private static func removeLeadingZeroes(_ value: String) -> String {
        let value = value.drop(while: { $0 == "0" })
        if value.isEmpty {
            return "0"
        } else {
            return String(value)
        }
    }

    private static func addChapterPart(_ value: String) -> String {
        if value.contains(".") {
            value
        } else {
            "\(value).5"
        }
    }

    private static func removeEditionTagHolders(_ title: String) -> String {
        var result = title
        result = cleanupRegex.stringByReplacingMatches(in: result, range: result.nsRange, withTemplate: "")
        result = mangaEditionRegex.stringByReplacingMatches(in: result, range: result.nsRange, withTemplate: "")
        return result
    }

    private static func removeDuplicateVolumeIfExists(_ filename: String) -> String {
        guard volumeRangeRegex.firstMatch(in: filename, range: filename.nsRange) == nil else {
            return filename
        }

        guard
            let duplicateMatch = duplicateVolumeRegex.firstMatch(in: filename, range: filename.nsRange),
            let firstVolumeStart = Range(duplicateMatch.range(at: 1), in: filename)?.lowerBound
        else {
            return filename
        }

        guard
            let volumeNumberMatch = volumeNumberRegex.firstMatch(in: filename, range: NSRange(firstVolumeStart..<filename.endIndex, in: filename)),
            let volumeNumberEnd = Range(volumeNumberMatch.range, in: filename)?.upperBound
        else {
            return filename
        }

        if let secondVolumeMatch = volumeNumberRegex.firstMatch(in: filename, range: NSRange(volumeNumberEnd..<filename.endIndex, in: filename)) {
            let truncateIndex = filename.index(filename.startIndex, offsetBy: secondVolumeMatch.range.location)
            return filename[..<truncateIndex].trimmingCharacters(in: [" ", "-", "_"])
        }

        return filename
    }

    private static func removeDuplicateChapterIfExists(_ filename: String) -> String {
        guard chapterRangeRegex.firstMatch(in: filename, range: filename.nsRange) == nil else {
            return filename
        }

        guard
            let duplicateMatch = duplicateChapterRegex.firstMatch(in: filename, range: filename.nsRange),
            let firstChapterStart = Range(duplicateMatch.range(at: 1), in: filename)?.lowerBound
        else {
            return filename
        }

        guard
            let chapterNumberMatch = chapterNumberRegex.firstMatch(in: filename, range: NSRange(firstChapterStart..<filename.endIndex, in: filename)),
            let chapterNumberEnd = Range(chapterNumberMatch.range, in: filename)?.upperBound
        else {
            return filename
        }

        if let secondChapterMatch = chapterNumberRegex.firstMatch(in: filename, range: NSRange(chapterNumberEnd..<filename.endIndex, in: filename)) {
            let truncateIndex = filename.index(filename.startIndex, offsetBy: secondChapterMatch.range.location)
            return filename[..<truncateIndex].trimmingCharacters(in: [" ", "-", "_"])
        }

        return filename
    }

    private static func regex(_ pattern: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> NSRegularExpression {
        // Patterns are static and validated against the upstream Kavita suite.
        try! NSRegularExpression(pattern: pattern, options: options)
    }
}

private extension String {
    var nsRange: NSRange {
        NSRange(startIndex..., in: self)
    }
}
