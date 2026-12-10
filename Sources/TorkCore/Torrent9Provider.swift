import Foundation

private actor Torrent9MirrorCache {
    private var cachedBaseURL: String?
    private var cachedAt: Date?
    private let ttl: TimeInterval = 900

    func get() -> String? {
        guard let cachedBaseURL, let cachedAt, Date().timeIntervalSince(cachedAt) < ttl else {
            return nil
        }
        return cachedBaseURL
    }

    func set(_ url: String) {
        cachedBaseURL = url
        cachedAt = Date()
    }

    func invalidate() {
        cachedBaseURL = nil
        cachedAt = nil
    }
}

/// Searches Torrent9 by dynamically resolving its active official mirror URL and scraping search + magnet links.
public struct Torrent9Provider: TorrentProvider {
    public let name: String = "torrent9"
    private let client: HTTPClient
    private let entryURLs: [String]
    private let mirrorCache = Torrent9MirrorCache()

    public static let defaultEntryURLs = [
        "https://www.torrent9.to",
        "https://torrent9.to",
        "https://www7.torrent9.to",
        "https://www.torrent9.gg",
        "https://www.torrent9.dev",
        "https://www.torrent9.ac"
    ]

    public init(client: HTTPClient = HTTPClient(), entryURLs: [String] = defaultEntryURLs) {
        self.client = client
        self.entryURLs = entryURLs.isEmpty ? Self.defaultEntryURLs : entryURLs
    }

    struct ParsedRow: Sendable {
        let title: String
        let path: String
        let sizeBytes: Int64
        let seeders: Int
        let leechers: Int
        let categoryKind: String?
    }

    public func supports(scope: SearchScope) -> Bool { scope != .android }

    public func search(query: String) async throws -> [TorrentResult] {
        try await search(query: query, scope: .all, page: 1)
    }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        try await search(query: query, scope: scope, page: 1)
    }

    public func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult] {
        let baseURL = try await resolveOfficialBaseURL()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let searchURL = Self.buildSearchURL(baseURL: baseURL, query: trimmed, scope: scope, page: page) else {
            throw ProviderError.invalidURL
        }

        let htmlData: Data
        do {
            htmlData = try await client.getData(from: searchURL)
        } catch {
            await mirrorCache.invalidate()
            let freshBase = try await resolveOfficialBaseURL()
            guard let retryURL = Self.buildSearchURL(baseURL: freshBase, query: trimmed, scope: scope, page: page) else {
                throw error
            }
            htmlData = try await client.getData(from: retryURL)
        }

        guard let html = String(data: htmlData, encoding: .utf8) ?? String(data: htmlData, encoding: .isoLatin1) else {
            throw ProviderError.invalidResponseFormat(CoreL10n.t("err.torrent9.decode"))
        }

        let rows = Self.parseSearchRows(html: html, scope: scope)
        if rows.isEmpty {
            return []
        }

        let topRows = Array(rows.prefix(18))
        return await withTaskGroup(of: TorrentResult?.self) { group in
            for row in topRows {
                group.addTask {
                    guard let detailURL = URL(string: "\(baseURL)\(row.path)") else { return nil }
                    guard let detailData = try? await client.getData(from: detailURL),
                          let detailHTML = String(data: detailData, encoding: .utf8) ?? String(data: detailData, encoding: .isoLatin1),
                          let rawMagnet = Self.extractMagnetLink(from: detailHTML),
                          let hash = Magnet.extractInfoHash(from: rawMagnet) else {
                        return nil
                    }
                    let extractedTrackers = Magnet.extractTrackers(from: rawMagnet)
                    let trackers = Magnet.mergeTrackers(extractedTrackers, Magnet.defaultTrackers)
                    let magnet = Magnet.build(infoHash: hash, name: row.title, trackers: trackers)

                    return TorrentResult(
                        title: row.title,
                        infoHash: hash,
                        magnet: magnet,
                        sizeBytes: row.sizeBytes,
                        seeders: row.seeders,
                        leechers: row.leechers,
                        source: name,
                        trackers: trackers,
                        category: Self.mapCategory(row.categoryKind),
                        trusted: false
                    )
                }
            }

            var results: [TorrentResult] = []
            for await item in group {
                if let item {
                    results.append(item)
                }
            }
            return results
        }
    }

    /// Resolves and caches the currently active official Torrent9 base URL.
    public func resolveOfficialBaseURL() async throws -> String {
        if let cached = await mirrorCache.get() {
            return cached
        }

        var lastError: Error = ProviderError.allMirrorsFailed(name)
        for candidate in entryURLs {
            guard let url = URL(string: candidate) else { continue }
            do {
                let (data, finalURL) = try await client.getDataAndFinalURL(from: url)
                let html = (String(data: data, encoding: .utf8) ?? "").lowercased()
                guard html.contains("/search_torrent/") && html.contains("torrent9") else {
                    lastError = ProviderError.invalidResponseFormat(CoreL10n.t("err.torrent9.mirror"))
                    continue
                }
                if let scheme = finalURL.scheme?.lowercased(), scheme == "https",
                   let host = finalURL.host, !host.isEmpty {
                    let resolved = "\(scheme)://\(host)"
                    await mirrorCache.set(resolved)
                    return resolved
                }
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    static func buildSearchURL(baseURL: String, query: String, scope: SearchScope = .all, page: Int = 1) -> URL? {
        let cleanBase = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let pageSuffix = page > 1 ? ",page-\(page)" : ""

        if trimmed.isEmpty {
            let path: String
            switch scope {
            case .all, .movies: path = "torrents_films.html\(pageSuffix)"
            case .series: path = "torrents_series.html\(pageSuffix)"
            case .documentaries: path = "search_torrent/documentaire.html,trie-seeds-d\(pageSuffix)"
            case .tvShows: path = "search_torrent/emission.html,trie-seeds-d\(pageSuffix)"
            case .pcGames, .macGames, .android: path = "torrents_jeux-pc.html\(pageSuffix)"
            case .books: path = "torrents_ebook.html\(pageSuffix)"
            }
            return URL(string: "\(cleanBase)/\(path)")
        }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trimmed
        return URL(string: "\(cleanBase)/search_torrent/\(encoded).html,trie-seeds-d\(pageSuffix)")
    }

    private static let tbodyRegex = try! NSRegularExpression(pattern: #"(?is)<tbody>(.*?)</tbody>"#)
    private static let trRegex = try! NSRegularExpression(pattern: #"(?is)<tr>(.*?)</tr>"#)
    private static let linkRegex = try! NSRegularExpression(pattern: #"(?is)<a[^>]*title="([^"]+)"[^>]*href="(/torrent/[^"]+)"[^>]*>"#)
    private static let tdRegex = try! NSRegularExpression(pattern: #"(?is)<td[^>]*>(.*?)</td>"#)
    private static let magnetRegex = try! NSRegularExpression(pattern: #"href="(magnet:\?xt=urn:btih:[^"]+)""#)
    private static let stripHTMLRegex = try! NSRegularExpression(pattern: #"<[^>]+>"#)

    static func parseSearchRows(html: String, scope: SearchScope) -> [ParsedRow] {
        let fullRange = NSRange(html.startIndex..<html.endIndex, in: html)
        guard let tbodyMatch = tbodyRegex.firstMatch(in: html, range: fullRange),
              let tbodyRange = Range(tbodyMatch.range, in: html) else {
            return []
        }
        let tbody = String(html[tbodyRange])
        let rowMatches = matches(in: tbody, regex: trRegex)
        var parsed: [ParsedRow] = []

        for rowHTML in rowMatches {
            guard let linkMatch = firstCaptureGroups(in: rowHTML, regex: linkRegex),
                  linkMatch.count >= 2 else {
                continue
            }

            let title = decodeHTMLEntities(linkMatch[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            let path = linkMatch[1]
            guard !title.isEmpty else { continue }

            let categoryKind = detectCategoryKind(in: rowHTML)
            guard matchesScope(categoryKind: categoryKind, title: title, scope: scope) else {
                continue
            }

            let cells = matches(in: rowHTML, regex: tdRegex)
            let sizeText = cells.count >= 3 ? stripHTML(cells[2]) : ""
            let seedersText = cells.count >= 4 ? stripHTML(cells[3]) : "0"
            let leechersText = cells.count >= 5 ? stripHTML(cells[4]) : "0"

            let sizeBytes = Magnet.parseHumanSize(sizeText)
            let seeders = Int(seedersText.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()) ?? 0
            let leechers = Int(leechersText.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()) ?? 0

            parsed.append(
                ParsedRow(
                    title: title,
                    path: path,
                    sizeBytes: sizeBytes,
                    seeders: seeders,
                    leechers: leechers,
                    categoryKind: categoryKind
                )
            )
        }
        return parsed
    }

    static func extractMagnetLink(from html: String) -> String? {
        guard let groups = firstCaptureGroups(in: html, regex: magnetRegex),
              let magnet = groups.first else {
            return nil
        }
        return decodeHTMLEntities(magnet)
    }

    private static func detectCategoryKind(in rowHTML: String) -> String? {
        let lower = rowHTML.lowercased()
        if lower.contains("fa-video-camera") || lower.contains("fa-film") { return "film" }
        if lower.contains("fa-tv") { return "tv" }
        if lower.contains("fa-book") { return "ebook" }
        if lower.contains("fa-music") || lower.contains("fa-headphones") { return "audio" }
        if lower.contains("fa-gamepad") { return "game" }
        return nil
    }

    private static func matchesScope(categoryKind: String?, title: String, scope: SearchScope) -> Bool {
        guard let kind = categoryKind else { return true }
        switch scope {
        case .all:
            return true
        case .movies:
            return kind == "film"
        case .series:
            return kind == "tv"
        case .documentaries, .tvShows:
            return kind == "film" || kind == "tv"
        case .pcGames:
            return kind == "game" && !title.lowercased().contains("mac")
        case .macGames:
            return kind == "game" && title.lowercased().contains("mac")
        case .books:
            return kind == "ebook" || kind == "audio"
        case .android:
            return false
        }
    }

    private static func mapCategory(_ kind: String?) -> String? {
        switch kind {
        case "film": return "201"
        case "tv": return "205"
        case "ebook": return "601"
        case "audio": return "102"
        case "game": return "401"
        default: return nil
        }
    }

    private static func matches(in text: String, regex: NSRegularExpression) -> [String] {
        let nsText = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: nsText.length)).map {
            nsText.substring(with: $0.range)
        }
    }

    private static func firstCaptureGroups(in text: String, regex: NSRegularExpression) -> [String]? {
        let nsText = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)) else {
            return nil
        }
        return (1..<match.numberOfRanges).map { idx in
            let range = match.range(at: idx)
            return range.location != NSNotFound ? nsText.substring(with: range) : ""
        }
    }

    private static func stripHTML(_ html: String) -> String {
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        return stripHTMLRegex.stringByReplacingMatches(in: html, range: range, withTemplate: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func decodeHTMLEntities(_ str: String) -> String {
        str.replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#039;", with: "'")
            .replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
    }
}
