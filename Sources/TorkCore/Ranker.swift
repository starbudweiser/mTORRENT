import Foundation

/// Normalizes, tags, deduplicates, and scores torrent results.
public enum Ranker {
    private static let noisePatterns = [
        "camrip", "hdcam", "hdts", "telesync", "telecine", "screener",
        "dvdscr", "password", "crack", "keygen", "xxx"
    ]

    private static let compiledTagMatchers: [(label: String, regex: NSRegularExpression)] = {
        let patterns: [(String, String)] = [
            ("2160p", #"(?i)\b(2160p|4k|uhd)\b"#),
            ("1080p", #"(?i)\b1080p\b"#),
            ("720p", #"(?i)\b720p\b"#),
            ("REMUX", #"(?i)\bremux\b"#),
            ("BluRay", #"(?i)\b(blu-?ray|bdrip|brrip)\b"#),
            ("WEB-DL", #"(?i)\b(web-?dl|webrip)\b"#),
            ("HEVC", #"(?i)\b(x265|h\.?265|hevc)\b"#),
            ("x264", #"(?i)\b(x264|h\.?264|avc)\b"#),
            ("HDR", #"(?i)\b(hdr(?:10\+?)?|dolby\.?vision|\bdv\b)\b"#),
            ("Atmos", #"(?i)\batmos\b"#),
            ("EPUB", #"(?i)\bepub\b"#),
            ("PDF", #"(?i)\bpdf\b"#),
            ("MOBI", #"(?i)\bmobi\b"#),
            ("AZW3", #"(?i)\b(azw3?|kf8)\b"#),
            ("CBZ", #"(?i)\bcbz\b"#),
            ("CBR", #"(?i)\bcbr\b"#),
            ("DJVU", #"(?i)\bdjvu\b"#),
            ("MP3", #"(?i)\bmp3\b"#),
            ("M4B", #"(?i)\bm4b\b"#),
            ("FLAC", #"(?i)\bflac\b"#),
            ("Audio", #"(?i)\b(audiobook|audio[\s._-]?book|livre[\s._-]?audio)\b"#),
            ("FR", #"(?i)\b(fr|fre|fra|french|français|francais|truefrench|subfrench|vff|vfq|vf2|vf|vostfr)\b"#),
            ("EN", #"(?i)\b(eng|english|anglais)\b"#),
            ("MULTI", #"(?i)\bmulti\b"#)
        ]
        return patterns.compactMap { label, pat in
            (try? NSRegularExpression(pattern: pat)).map { (label, $0) }
        }
    }()

    private static let otherLanguageRegex = try! NSRegularExpression(
        pattern: #"(?i)\b(ger|german|deutsch|esp|spanish|espanol|español|castellano|latino|ita|italian|italiano|rus|russian|por|portuguese|pt-br|dublado|pol|polish|lektor|dutch|nederlands|turkish|turkce|arabic|hindi|jpn|japanese|raw|kor|korean|chs|cht|chinese)\b"#
    )

    private static let frenchHintRegex = try! NSRegularExpression(
        pattern: #"(?i)([éèêëàâäîïôöùûüçœ]|\b(tome|integrale|intégrale|coffret|saison|hors[\s._-]?serie)\b)"#
    )

    private static let tokenizeRegex = try! NSRegularExpression(pattern: #"[^a-z0-9]+"#)

    private static let documentaryRegex = try! NSRegularExpression(
        pattern: #"(?i)\b(documentary|documentaire|natgeo|national[\s._-]?geographic|bbc|arte|nova|discovery|imax|history[\s._-]?channel)\b"#
    )

    private static func matches(_ regex: NSRegularExpression, in text: String) -> Bool {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.firstMatch(in: text, range: range) != nil
    }

    /// Extracts normalized quality/codec/format/language tags from a release title.
    public static func extractTags(from title: String) -> [String] {
        var tags: [String] = []
        tags.reserveCapacity(4)
        let range = NSRange(title.startIndex..<title.endIndex, in: title)
        for matcher in compiledTagMatchers {
            if matcher.regex.firstMatch(in: title, range: range) != nil {
                tags.append(matcher.label)
            }
        }
        return tags
    }

    /// Returns true if a result matches at least one of the selected language filters (empty set = all languages).
    public static func matchesLanguages(_ result: TorrentResult, selected: Set<LanguageFilter>) -> Bool {
        if selected.isEmpty {
            return true
        }

        let tags = result.tags.isEmpty ? extractTags(from: result.title) : result.tags
        let hasOtherLanguage = matches(otherLanguageRegex, in: result.title)
        let hasFrenchHint = !tags.contains("EN")
            && !hasOtherLanguage
            && matches(frenchHintRegex, in: result.title)

        let isFrench = tags.contains("FR")
            || tags.contains("MULTI")
            || result.sources.contains("torrent9")
            || result.sources.contains("oxtorrent")
            || hasFrenchHint
        let isEnglish = tags.contains("EN")
            || tags.contains("MULTI")
            || result.sources.contains("yts")
            || (!isFrench && !hasOtherLanguage)

        if selected.contains(.french) && isFrench {
            return true
        }
        if selected.contains(.english) && isEnglish {
            return true
        }
        return false
    }

    /// Returns true if the title contains common low-quality or spam markers.
    public static func isNoisy(_ title: String, query: String) -> Bool {
        let lowerTitle = title.lowercased()
        let lowerQuery = query.lowercased()
        for marker in noisePatterns {
            if lowerTitle.contains(marker) && !lowerQuery.contains(marker) {
                return true
            }
        }
        return false
    }

    /// Normalizes a title into lowercase alphanumeric tokens for relevance matching.
    public static func tokenize(_ text: String) -> [String] {
        let lowered = text.lowercased()
        let range = NSRange(lowered.startIndex..<lowered.endIndex, in: lowered)
        let separated = tokenizeRegex.stringByReplacingMatches(in: lowered, range: range, withTemplate: " ")
        return separated.split(separator: " ").map(String.init)
    }

    /// Computes a composite score combining query token relevance, phrase match, log-scaled seeders, trust, and penalties.
    public static func score(result: TorrentResult, query: String, scope: SearchScope = .all) -> Double {
        let queryTokensList = tokenize(query)
        let titleTokensList = tokenize(result.title)
        let queryTokens = Set(queryTokensList)
        let titleTokens = Set(titleTokensList)

        var relevance = 0.0
        var coveragePenalty = 0.0
        if !queryTokens.isEmpty {
            let matched = queryTokens.intersection(titleTokens).count
            relevance = (Double(matched) / Double(queryTokens.count)) * 50.0
            if queryTokens.count >= 2 && matched * 2 < queryTokens.count {
                coveragePenalty = -30.0
            }
        }

        let normalizedQuery = queryTokensList.joined(separator: " ")
        let normalizedTitle = titleTokensList.joined(separator: " ")
        let phraseBonus = (!normalizedQuery.isEmpty && normalizedTitle.contains(normalizedQuery)) ? 15.0 : 0.0

        let seederScore = result.seeders > 0 ? log10(Double(result.seeders) + 1.0) * 18.0 : -25.0
        let trustBonus = result.trusted ? 8.0 : 0.0
        let multiSourceBonus = Double(max(0, result.sources.count - 1)) * 4.0
        let noisePenalty = isNoisy(result.title, query: query) ? -25.0 : 0.0
        let docBonus = (scope == .documentaries && matches(documentaryRegex, in: result.title)) ? 18.0 : 0.0

        return relevance + phraseBonus + coveragePenalty + seederScore + trustBonus + multiSourceBonus + noisePenalty + docBonus
    }

    /// Deduplicates results by infoHash (merging trackers & sources, keeping highest seeders) and sorts by score.
    public static func mergeAndRank(_ results: [TorrentResult], query: String, scope: SearchScope = .all) -> [TorrentResult] {
        var byHash: [String: TorrentResult] = [:]
        var noHash: [TorrentResult] = []

        for var item in results {
            let hash = item.infoHash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if hash.isEmpty {
                item.tags = extractTags(from: item.title)
                item.score = score(result: item, query: query, scope: scope)
                noHash.append(item)
                continue
            }

            if var existing = byHash[hash] {
                existing.seeders = max(existing.seeders, item.seeders)
                existing.leechers = max(existing.leechers, item.leechers)
                if existing.sizeBytes == 0 && item.sizeBytes > 0 {
                    existing.sizeBytes = item.sizeBytes
                }
                existing.trusted = existing.trusted || item.trusted
                for src in item.sources where !existing.sources.contains(src) {
                    existing.sources.append(src)
                }
                existing.trackers = Magnet.mergeTrackers(existing.trackers, item.trackers)
                existing.magnet = Magnet.build(
                    infoHash: hash,
                    name: existing.title,
                    trackers: existing.trackers
                )
                byHash[hash] = existing
            } else {
                item.infoHash = hash
                item.trackers = Magnet.mergeTrackers(item.trackers)
                item.magnet = Magnet.build(
                    infoHash: hash,
                    name: item.title,
                    trackers: item.trackers
                )
                byHash[hash] = item
            }
        }

        var merged = Array(byHash.values) + noHash
        for idx in merged.indices {
            merged[idx].tags = extractTags(from: merged[idx].title)
            merged[idx].score = score(result: merged[idx], query: query, scope: scope)
        }

        return merged.sorted {
            if $0.score != $1.score {
                return $0.score > $1.score
            }
            return $0.seeders > $1.seeders
        }
    }
}
