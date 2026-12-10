import Foundation

/// Searches The Pirate Bay via `apibay.org` and its public mirrors.
public struct PirateBayProvider: TorrentProvider {
    public let name: String = "tpb"
    private let client: HTTPClient
    private let mirrors: [String]

    public static let defaultMirrors = [
        "https://apibay.org"
    ]

    public init(client: HTTPClient = HTTPClient(), mirrors: [String] = defaultMirrors) {
        self.client = client
        self.mirrors = mirrors.isEmpty ? Self.defaultMirrors : mirrors
    }

    struct APIBayItem: Decodable, Sendable {
        let id: FlexibleInt
        let name: String
        let infoHash: String
        let seeders: FlexibleInt
        let leechers: FlexibleInt
        let size: FlexibleInt64
        let category: FlexibleInt
        let status: String?

        enum CodingKeys: String, CodingKey {
            case id, name, seeders, leechers, size, category, status
            case infoHash = "info_hash"
        }
    }

    public static let movieCategories = "201,202,207,209,211"
    public static let tvCategories = "205,208,212"
    public static let documentaryCategories = "201,205,207,208,211,212"
    public static let pcGameCategories = "401"
    public static let macGameCategories = "402"
    public static let bookCategories = "601,602"

    public static let androidCategories = "306,408"

    public static func categories(for scope: SearchScope) -> String? {
        switch scope {
        case .all: return nil
        case .movies: return movieCategories
        case .series, .tvShows: return tvCategories
        case .documentaries: return documentaryCategories
        case .pcGames: return pcGameCategories
        case .macGames: return macGameCategories
        case .books: return bookCategories
        case .android: return androidCategories
        }
    }

    public func supports(scope: SearchScope) -> Bool {
        switch scope {
        case .all, .movies, .series, .documentaries, .tvShows, .android:
            return true
        case .pcGames, .macGames, .books:
            return false
        }
    }

    public func search(query: String) async throws -> [TorrentResult] {
        try await search(query: query, scope: .all, page: 1)
    }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        try await search(query: query, scope: scope, page: 1)
    }

    public func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var lastError: Error = ProviderError.allMirrorsFailed(name)

        for base in mirrors {
            guard let url = Self.buildSearchURL(base: base, query: trimmed, scope: scope) else {
                lastError = ProviderError.invalidURL
                continue
            }

            do {
                let data = try await client.getData(from: url)
                let allItems = try Self.decodeItems(data: data, sourceName: name)
                if trimmed.isEmpty {
                    let pageSize = 25
                    let startIdx = max(0, page - 1) * pageSize
                    if startIdx >= allItems.count { return [] }
                    let endIdx = min(allItems.count, startIdx + pageSize)
                    return Array(allItems[startIdx..<endIdx])
                }
                return allItems
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    static func buildSearchURL(base: String, query: String, scope: SearchScope) -> URL? {
        let cleanBase = base.hasSuffix("/") ? String(base.dropLast()) : base
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            let path: String
            switch scope {
            case .all: path = "precompiled/data_top100_all.json"
            case .movies: path = "precompiled/data_top100_201.json"
            case .series, .tvShows: path = "precompiled/data_top100_205.json"
            case .documentaries: path = "precompiled/data_top100_200.json"
            case .pcGames: path = "precompiled/data_top100_401.json"
            case .macGames: path = "precompiled/data_top100_402.json"
            case .books: path = "precompiled/data_top100_600.json"
            case .android: path = "precompiled/data_top100_306.json"
            }
            return URL(string: "\(cleanBase)/\(path)")
        }

        let encodedQuery = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        if let cat = categories(for: scope) {
            return URL(string: "\(cleanBase)/q.php?q=\(encodedQuery)&cat=\(cat)")
        }
        return URL(string: "\(cleanBase)/q.php?q=\(encodedQuery)")
    }

    static func decodeItems(data: Data, sourceName: String = "tpb") throws -> [TorrentResult] {
        let items = try JSONDecoder().decode([APIBayItem].self, from: data)
        var results: [TorrentResult] = []
        for item in items {
            let hash = item.infoHash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if item.id.value == 0 && hash == String(repeating: "0", count: 40) {
                continue
            }
            guard !item.name.isEmpty, Magnet.isHexInfoHash(hash) else {
                continue
            }
            let trusted = item.status == "vip" || item.status == "trusted"
            let magnet = Magnet.build(infoHash: hash, name: item.name)
            results.append(
                TorrentResult(
                    title: item.name,
                    infoHash: hash,
                    magnet: magnet,
                    sizeBytes: item.size.value,
                    seeders: item.seeders.value,
                    leechers: item.leechers.value,
                    source: sourceName,
                    trackers: Magnet.defaultTrackers,
                    category: String(item.category.value),
                    trusted: trusted
                )
            )
        }
        return results
    }
}
