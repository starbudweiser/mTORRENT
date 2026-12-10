import Foundation

/// Searches the Knaben multi-tracker JSON API (`api.knaben.org/v1`), aggregating TPB, 1337x, EZTV, RuTracker, and more.
public struct KnabenProvider: TorrentProvider {
    public let name: String = "knaben"
    private let client: HTTPClient
    private let endpoint: String

    public init(client: HTTPClient = HTTPClient(), endpoint: String = "https://api.knaben.org/v1") {
        self.client = client
        self.endpoint = endpoint
    }

    struct SearchPayload: Encodable, Sendable {
        let query: String
        let categories: [Int]?
        let from: Int
        let size: Int
        let order_by: String
        let hide_unsafe: Bool
    }

    struct KnabenResponse: Decodable, Sendable {
        let hits: [KnabenHit]?
    }

    struct KnabenHit: Decodable, Sendable {
        let title: String?
        let hash: String?
        let bytes: FlexibleInt64?
        let seeders: FlexibleInt?
        let liveSeeders: FlexibleInt?
        let peers: FlexibleInt?
        let livePeers: FlexibleInt?
        let magnetUrl: String?
        let category: String?
        let trackerId: String?
    }

    public static func categoryIDs(for scope: SearchScope) -> [Int]? {
        switch scope {
        case .all: return nil
        case .movies: return [3001000, 3002000, 3003000]
        case .series: return [2001000, 2002000, 2003000, 2005000]
        case .documentaries: return [2004000]
        case .tvShows: return [2008000, 2007000]
        case .pcGames: return [4001000]
        case .macGames: return [4003000]
        case .books: return [9000000, 1003000]
        case .android: return [8001000]
        }
    }

    private static let browseAllCategories = [3001000, 3003000, 2001000, 2003000, 4001000, 9000000]

    public func search(query: String) async throws -> [TorrentResult] {
        try await search(query: query, scope: .all, page: 1)
    }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        try await search(query: query, scope: scope, page: 1)
    }

    public func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult] {
        guard let url = URL(string: endpoint) else {
            throw ProviderError.invalidURL
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var effectiveQuery = trimmed
        let effectiveCategories: [Int]?
        if trimmed.isEmpty {
            effectiveQuery = scope == .macGames ? "game" : (scope == .android ? "apk" : "*")
            effectiveCategories = scope == .all ? Self.browseAllCategories : Self.categoryIDs(for: scope)
        } else {
            if scope == .macGames && !effectiveQuery.lowercased().contains("mac") {
                effectiveQuery += " mac"
            }
            effectiveCategories = Self.categoryIDs(for: scope)
        }

        let pageSize = 35
        let offset = max(0, page - 1) * pageSize
        let payload = SearchPayload(
            query: effectiveQuery,
            categories: effectiveCategories,
            from: offset,
            size: pageSize,
            order_by: "seeders",
            hide_unsafe: true
        )
        let body = try JSONEncoder().encode(payload)
        let data = try await client.postJSON(to: url, body: body)
        return try Self.decodeResponse(data: data, sourceName: name)
    }

    static func decodeResponse(data: Data, sourceName: String = "knaben") throws -> [TorrentResult] {
        let decoded = try JSONDecoder().decode(KnabenResponse.self, from: data)
        var results: [TorrentResult] = []
        for hit in decoded.hits ?? [] {
            guard let title = hit.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
                continue
            }
            let rawHash = hit.hash?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
            let hash = Magnet.isHexInfoHash(rawHash)
                ? rawHash
                : (hit.magnetUrl.flatMap { Magnet.extractInfoHash(from: $0) } ?? "")
            guard Magnet.isHexInfoHash(hash) else { continue }

            let hitTrackers = hit.magnetUrl.map { Magnet.extractTrackers(from: $0) } ?? []
            let trackers = Magnet.mergeTrackers(hitTrackers, Magnet.defaultTrackers)
            let magnet = Magnet.build(infoHash: hash, name: title, trackers: trackers)
            let seeders = max(hit.liveSeeders?.value ?? 0, hit.seeders?.value ?? 0)
            let leechers = max(hit.livePeers?.value ?? 0, hit.peers?.value ?? 0)
            let trusted = hit.trackerId == "yts" || hit.trackerId == "eztv" || hit.trackerId == "nyaasi"

            results.append(
                TorrentResult(
                    title: title,
                    infoHash: hash,
                    magnet: magnet,
                    sizeBytes: hit.bytes?.value ?? 0,
                    seeders: seeders,
                    leechers: leechers,
                    source: sourceName,
                    trackers: trackers,
                    category: hit.category,
                    trusted: trusted
                )
            )
        }
        return results
    }
}
