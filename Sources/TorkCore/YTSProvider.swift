import Foundation

/// Searches YTS movies via `yts.mx` and fallback mirrors.
public struct YTSProvider: TorrentProvider {
    public let name: String = "yts"
    private let client: HTTPClient
    private let mirrors: [String]

    public static let defaultMirrors = [
        "https://yts.rs",
        "https://yts.lt",
        "https://yts.am"
    ]

    public init(client: HTTPClient = HTTPClient(), mirrors: [String] = defaultMirrors) {
        self.client = client
        self.mirrors = mirrors.isEmpty ? Self.defaultMirrors : mirrors
    }

    struct YTSResponse: Decodable, Sendable {
        let status: String
        let data: YTSData?
    }

    struct YTSData: Decodable, Sendable {
        let movies: [YTSMovie]?
    }

    struct YTSMovie: Decodable, Sendable {
        let titleLong: String
        let torrents: [YTSTorrent]?

        enum CodingKeys: String, CodingKey {
            case titleLong = "title_long"
            case torrents
        }
    }

    struct YTSTorrent: Decodable, Sendable {
        let hash: String
        let quality: String
        let sizeBytes: Int64
        let seeds: Int
        let peers: Int

        enum CodingKeys: String, CodingKey {
            case hash, quality, seeds, peers
            case sizeBytes = "size_bytes"
        }
    }

    public func supports(scope: SearchScope) -> Bool {
        scope == .all || scope == .movies
    }

    public func search(query: String) async throws -> [TorrentResult] {
        try await search(query: query, scope: .all, page: 1)
    }

    public func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var lastError: Error = ProviderError.allMirrorsFailed(name)

        for base in mirrors {
            let cleanBase = base.hasSuffix("/") ? String(base.dropLast()) : base
            var comps = URLComponents(string: "\(cleanBase)/api/v2/list_movies.json")
            var items = [
                URLQueryItem(name: "sort_by", value: "seeds"),
                URLQueryItem(name: "limit", value: "25"),
                URLQueryItem(name: "page", value: "\(max(1, page))")
            ]
            if !trimmed.isEmpty {
                items.append(URLQueryItem(name: "query_term", value: trimmed))
            }
            comps?.queryItems = items

            guard let url = comps?.url else {
                lastError = ProviderError.invalidURL
                continue
            }

            do {
                let data = try await client.getData(from: url)
                return try Self.decodeResponse(data: data, sourceName: name)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    static func decodeResponse(data: Data, sourceName: String = "yts") throws -> [TorrentResult] {
        let decoded = try JSONDecoder().decode(YTSResponse.self, from: data)
        guard decoded.status == "ok" else {
            throw ProviderError.invalidResponseFormat("yts status=\(decoded.status)")
        }
        var results: [TorrentResult] = []
        for movie in decoded.data?.movies ?? [] {
            for torrent in movie.torrents ?? [] {
                let hash = torrent.hash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard Magnet.isHexInfoHash(hash) else { continue }
                let title = "\(movie.titleLong) [\(torrent.quality)]"
                let magnet = Magnet.build(infoHash: hash, name: title)
                results.append(
                    TorrentResult(
                        title: title,
                        infoHash: hash,
                        magnet: magnet,
                        sizeBytes: torrent.sizeBytes,
                        seeders: torrent.seeds,
                        leechers: torrent.peers,
                        source: sourceName,
                        trackers: Magnet.defaultTrackers,
                        category: "movies",
                        trusted: true
                    )
                )
            }
        }
        return results
    }
}
