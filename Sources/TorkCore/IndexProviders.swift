import Foundation

/// Portails généralistes ajoutés : TorrentCSV, TheRARBG, BitSearch, TorrentDownloads.
/// Ils servent la recherche « tout » et la section Android ; TheRARBG classe aussi films et séries.
private func providerResult(
    title: String, hash: String, size: Int64, seeders: Int, leechers: Int,
    source: String, category: String? = nil, trusted: Bool = false
) -> TorrentResult? {
    let hash = hash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard !title.isEmpty, Magnet.isHexInfoHash(hash) else { return nil }
    return TorrentResult(
        title: title, infoHash: hash, magnet: Magnet.build(infoHash: hash, name: title),
        sizeBytes: size, seeders: seeders, leechers: leechers, source: source,
        trackers: Magnet.defaultTrackers, category: category, trusted: trusted
    )
}

/// Termes envoyés au portail : la section Android exige « apk », et une navigation sans mot-clé aussi.
private func effectiveQuery(_ query: String, scope: SearchScope) -> String {
    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard scope == .android, !AndroidFilter.matches(trimmed) else { return trimmed }
    return trimmed.isEmpty ? "apk" : "\(trimmed) apk"
}

/// Ne garde que les titres qui annoncent un paquet Android.
public enum AndroidFilter {
    public static func matches(_ title: String) -> Bool {
        title.range(of: #"(?i)(?<![a-z])(apk|xapk|apks|android)(?![a-z])"#, options: .regularExpression) != nil
    }

    static func apply(_ items: [TorrentResult], scope: SearchScope) -> [TorrentResult] {
        scope == .android ? items.filter { matches($0.title) } : items
    }
}

private func queryURL(_ base: String, _ items: [String: String]) throws -> URL {
    var components = URLComponents(string: base)
    components?.queryItems = items.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
    guard let url = components?.url else { throw ProviderError.invalidURL }
    return url
}

public struct TorrentCSVProvider: TorrentProvider {
    public let name = "torrentcsv"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { scope == .all || scope == .android }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .all) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        let term = effectiveQuery(query, scope: scope)
        guard !term.isEmpty else { return [] }
        let url = try queryURL("https://torrents-csv.com/service/search", ["q": term, "size": "40"])
        return AndroidFilter.apply(try Self.decode(await client.getData(from: url)), scope: scope)
    }

    static func decode(_ data: Data) throws -> [TorrentResult] {
        struct Response: Decodable {
            struct Item: Decodable {
                let infohash: String
                let name: String
                let size_bytes: FlexibleInt64?
                let seeders: FlexibleInt?
                let leechers: FlexibleInt?
            }
            let torrents: [Item]
        }
        return try JSONDecoder().decode(Response.self, from: data).torrents.compactMap {
            providerResult(title: $0.name, hash: $0.infohash, size: $0.size_bytes?.value ?? 0,
                           seeders: $0.seeders?.value ?? 0, leechers: $0.leechers?.value ?? 0, source: "torrentcsv")
        }
    }
}

public struct TheRARBGProvider: TorrentProvider {
    public let name = "therarbg"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { [.all, .movies, .series, .android].contains(scope) }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .all) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        let term = effectiveQuery(query, scope: scope)
        let encoded = term.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        guard !encoded.isEmpty,
              let url = URL(string: "https://therarbg.to/get-posts/keywords:\(encoded):format:json/") else { return [] }
        return AndroidFilter.apply(try Self.decode(await client.getData(from: url), scope: scope), scope: scope)
    }

    static func decode(_ data: Data, scope: SearchScope) throws -> [TorrentResult] {
        struct Response: Decodable {
            struct Item: Decodable {
                let n: String
                let h: String
                let c: String?
                let s: FlexibleInt64?
                let se: FlexibleInt?
                let le: FlexibleInt?
            }
            let results: [Item]
        }
        return try JSONDecoder().decode(Response.self, from: data).results.compactMap { item in
            let category = item.c ?? ""
            guard category != "XXX" else { return nil }
            if scope == .movies, category != "Movies" { return nil }
            if scope == .series, category != "TV" { return nil }
            return providerResult(title: item.n, hash: item.h, size: item.s?.value ?? 0,
                                  seeders: item.se?.value ?? 0, leechers: item.le?.value ?? 0, source: "therarbg")
        }
    }
}

public struct BitSearchProvider: TorrentProvider {
    public let name = "bitsearch"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { scope == .all || scope == .android }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .all) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        let term = effectiveQuery(query, scope: scope)
        guard !term.isEmpty else { return [] }
        let url = try queryURL("https://bitsearch.eu/api/v1/search", ["q": term, "limit": "40", "sort": "seeders"])
        return AndroidFilter.apply(try Self.decode(await client.getData(from: url)), scope: scope)
    }

    static func decode(_ data: Data) throws -> [TorrentResult] {
        struct Response: Decodable {
            struct Item: Decodable {
                let infohash: String
                let title: String
                let size: FlexibleInt64?
                let seeders: FlexibleInt?
                let leechers: FlexibleInt?
                let verified: Bool?
            }
            let results: [Item]
        }
        return try JSONDecoder().decode(Response.self, from: data).results.compactMap {
            providerResult(title: $0.title, hash: $0.infohash, size: $0.size?.value ?? 0,
                           seeders: $0.seeders?.value ?? 0, leechers: $0.leechers?.value ?? 0,
                           source: "bitsearch", trusted: $0.verified ?? false)
        }
    }
}

public struct TorrentDownloadsProvider: TorrentProvider {
    public let name = "torrentdownloads"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { scope == .all || scope == .android }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .all) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        let term = effectiveQuery(query, scope: scope)
        guard !term.isEmpty else { return [] }
        let url = try queryURL("https://www.torrentdownloads.pro/rss.xml", ["new": "1", "type": "search", "search": term])
        return AndroidFilter.apply(try Self.decode(await client.getData(from: url)), scope: scope)
    }

    static func decode(_ data: Data) throws -> [TorrentResult] {
        let delegate = FeedDelegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() || !delegate.items.isEmpty else {
            throw ProviderError.invalidResponseFormat(CoreL10n.t("err.xml"))
        }
        return delegate.items.compactMap { item in
            providerResult(title: item["title"] ?? "", hash: item["info_hash"] ?? "",
                           size: Int64(item["size"] ?? "") ?? 0, seeders: Int(item["seeders"] ?? "") ?? 0,
                           leechers: Int(item["leechers"] ?? "") ?? 0, source: "torrentdownloads")
        }
    }

    private final class FeedDelegate: NSObject, XMLParserDelegate {
        var items: [[String: String]] = []
        private var current: [String: String]?
        private var text = ""

        func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            if element == "item" { current = [:] }
            text = ""
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(_ parser: XMLParser, foundCDATA block: Data) { text += String(data: block, encoding: .utf8) ?? "" }

        func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
            if element == "item", let current {
                items.append(current)
                self.current = nil
            } else {
                current?[element] = text.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
    }
}

private func captures(_ pattern: String, _ text: String) -> [[String]] {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
    let ns = text as NSString
    return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { match in
        (0..<match.numberOfRanges).map {
            match.range(at: $0).location == NSNotFound ? "" : ns.substring(with: match.range(at: $0))
        }
    }
}

private func unescaped(_ text: String) -> String {
    text.replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&#039;", with: "'")
        .replacingOccurrences(of: "&#39;", with: "'").replacingOccurrences(of: "&amp;", with: "&")
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

private func pathURL(_ base: String, _ term: String, _ suffix: String = "") throws -> URL {
    var allowed = CharacterSet.urlPathAllowed
    allowed.remove("/")
    guard let encoded = term.addingPercentEncoding(withAllowedCharacters: allowed),
          let url = URL(string: base + encoded + suffix) else { throw ProviderError.invalidURL }
    return url
}

/// LimeTorrents : flux RSS, l'empreinte est dans l'adresse du fichier .torrent.
public struct LimeTorrentsProvider: TorrentProvider {
    public let name = "limetorrents"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { scope == .android }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .android) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        let url = try pathURL("https://www.limetorrents.fun/searchrss/", effectiveQuery(query, scope: scope), "/")
        let xml = String(decoding: try await client.getData(from: url), as: UTF8.self)
        return AndroidFilter.apply(Self.decode(xml), scope: scope)
    }

    static func decode(_ xml: String) -> [TorrentResult] {
        captures(#"<item>(.*?)</item>"#, xml).compactMap { item in
            let body = item[1]
            return providerResult(
                title: unescaped(captures(#"<title>(.*?)</title>"#, body).first?[1] ?? ""),
                hash: captures(#"/torrent/([0-9a-fA-F]{40})\.torrent"#, body).first?[1] ?? "",
                size: Int64(captures(#"<size>(\d+)</size>"#, body).first?[1] ?? "") ?? 0,
                seeders: Int(captures(#"Seeds: (\d+)"#, body).first?[1] ?? "") ?? 0,
                leechers: Int(captures(#"Leechers:? (\d+)"#, body).first?[1] ?? "") ?? 0,
                source: "limetorrents")
        }
    }
}

/// BT4G : index DHT, flux RSS. Il ne donne pas le nombre de sources.
public struct BT4GProvider: TorrentProvider {
    public let name = "bt4g"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { scope == .android }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .android) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        let url = try queryURL("https://bt4gprx.com/search", ["q": effectiveQuery(query, scope: scope), "page": "rss"])
        let xml = String(decoding: try await client.getData(from: url), as: UTF8.self)
        return AndroidFilter.apply(Self.decode(xml), scope: scope)
    }

    static func decode(_ xml: String) -> [TorrentResult] {
        captures(#"<item>(.*?)</item>"#, xml).compactMap { item in
            let body = item[1]
            return providerResult(
                title: unescaped(captures(#"<title>(.*?)</title>"#, body).first?[1] ?? ""),
                hash: captures(#"urn:btih:([0-9a-fA-F]{40})"#, body).first?[1] ?? "",
                size: Magnet.parseHumanSize(captures(#"<br>\s*([\d.]+\s*[KMGT]?B)\s*<br>"#, body).first?[1] ?? ""),
                seeders: 0, leechers: 0, source: "bt4g")
        }
    }
}

/// Rutor : portail public russe, gros fonds d'applis Android avec sources affichées.
public struct RutorProvider: TorrentProvider {
    public let name = "rutor"
    private let client: HTTPClient
    public init(client: HTTPClient = HTTPClient()) { self.client = client }

    public func supports(scope: SearchScope) -> Bool { scope == .android }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .android) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        // Rutor annonce « Android » dans ses titres, rarement « apk ».
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let term = AndroidFilter.matches(trimmed) ? trimmed : "\(trimmed) android".trimmingCharacters(in: .whitespaces)
        let url = try pathURL("https://rutor.info/search/0/0/100/2/", term)
        let html = String(decoding: try await client.getData(from: url), as: UTF8.self)
        return AndroidFilter.apply(Self.decode(html), scope: scope)
    }

    static func decode(_ html: String) -> [TorrentResult] {
        captures(#"<tr class="(?:gai|tum)">(.*?)</tr>"#, html).compactMap { row in
            let body = row[1]
            let size = captures(#"<td align="right">([\d.]+)&nbsp;([KMGT]?B)</td>"#, body).first
            return providerResult(
                title: unescaped(captures(#"<a href="/torrent/\d+/[^"]*">(.*?)</a>"#, body).first?[1] ?? ""),
                hash: captures(#"urn:btih:([0-9a-fA-F]{40})"#, body).first?[1] ?? "",
                size: size.map { Magnet.parseHumanSize("\($0[1]) \($0[2])") } ?? 0,
                seeders: Int(captures(#"class="green">.*?&nbsp;(\d+)</span>"#, body).first?[1] ?? "") ?? 0,
                leechers: Int(captures(#"class="red">&nbsp;(\d+)</span>"#, body).first?[1] ?? "") ?? 0,
                source: "rutor")
        }
    }
}
