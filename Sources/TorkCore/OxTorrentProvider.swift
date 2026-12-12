import Foundation

/// OxTorrent : portail français public, rubrique « Ebook » (livres, BD, magazines, audio).
/// La liste donne titre, taille et pairs ; le magnet est sur la page de chaque fiche.
public struct OxTorrentProvider: TorrentProvider {
    public let name = "oxtorrent"
    private let client: HTTPClient
    private let bases: [String]

    public static let defaultBases = ["https://www.oxtorrent.co", "https://oxtorrent.co"]

    public init(client: HTTPClient = HTTPClient(), bases: [String] = defaultBases) {
        self.client = client
        self.bases = bases.isEmpty ? Self.defaultBases : bases
    }

    struct Row: Sendable {
        let title: String
        let path: String
        let sizeBytes: Int64
        let seeders: Int
        let leechers: Int
    }

    public func supports(scope: SearchScope) -> Bool { scope == .books }

    public func search(query: String) async throws -> [TorrentResult] { try await search(query: query, scope: .books) }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        guard scope == .books else { return [] }
        var lastError: Error = ProviderError.invalidURL
        for base in bases {
            guard let url = Self.searchURL(base: base, query: query) else { continue }
            do {
                let data = try await client.getData(from: url)
                guard let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
                    throw ProviderError.invalidResponseFormat(CoreL10n.t("err.torrent9.decode"))
                }
                return await resolve(rows: Array(Self.parseRows(html).prefix(18)), base: base)
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    static func searchURL(base: String, query: String) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return URL(string: "\(base)/torrents/ebook") }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)?
            .replacingOccurrences(of: "/", with: "%2F") ?? trimmed
        return URL(string: "\(base)/recherche/ebook/\(encoded)")
    }

    private func resolve(rows: [Row], base: String) async -> [TorrentResult] {
        await withTaskGroup(of: TorrentResult?.self) { group in
            for row in rows {
                group.addTask {
                    guard let url = URL(string: "\(base)\(row.path)"),
                          let data = try? await client.getData(from: url),
                          let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
                          let raw = Self.magnet(in: html),
                          let hash = Magnet.extractInfoHash(from: raw) else { return nil }
                    let trackers = Magnet.mergeTrackers(Magnet.extractTrackers(from: raw), Magnet.defaultTrackers)
                    return TorrentResult(
                        title: row.title, infoHash: hash,
                        magnet: Magnet.build(infoHash: hash, name: row.title, trackers: trackers),
                        sizeBytes: row.sizeBytes, seeders: row.seeders, leechers: row.leechers,
                        source: "oxtorrent", trackers: trackers, category: "601", trusted: false
                    )
                }
            }
            var results: [TorrentResult] = []
            for await item in group { if let item { results.append(item) } }
            return results
        }
    }

    private static let rowRegex = try! NSRegularExpression(pattern: #"(?is)<tr>(.*?)</tr>"#)
    private static let linkRegex = try! NSRegularExpression(pattern: #"(?is)<a[^>]*href="(/torrent/[^"]+)"[^>]*title="([^"]+)""#)
    private static let cellRegex = try! NSRegularExpression(pattern: #"(?is)<td[^>]*>(.*?)</td>"#)
    private static let tagRegex = try! NSRegularExpression(pattern: #"<[^>]+>"#)
    private static let magnetRegex = try! NSRegularExpression(pattern: #"href="(magnet:\?xt=urn:btih:[^"]+)""#)

    static func parseRows(_ html: String) -> [Row] {
        func groups(_ regex: NSRegularExpression, _ text: String) -> [[String]] {
            let ns = text as NSString
            return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
                (0..<m.numberOfRanges).map { i in
                    m.range(at: i).location == NSNotFound ? "" : ns.substring(with: m.range(at: i))
                }
            }
        }
        func plain(_ s: String) -> String {
            tagRegex.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func digits(_ s: String) -> Int { Int(s.filter(\.isNumber)) ?? 0 }

        return groups(rowRegex, html).compactMap { row in
            guard let link = groups(linkRegex, row[1]).first, link.count >= 3 else { return nil }
            let title = decode(link[2]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }
            let cells = groups(cellRegex, row[1]).map { plain($0[1]) }
            guard cells.count >= 4 else { return nil }
            return Row(title: title.replacingOccurrences(of: " en Torrent", with: ""), path: link[1],
                       sizeBytes: Magnet.parseHumanSize(cells[1]), seeders: digits(cells[2]), leechers: digits(cells[3]))
        }
    }

    static func magnet(in html: String) -> String? {
        let ns = html as NSString
        guard let m = magnetRegex.firstMatch(in: html, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return decode(ns.substring(with: m.range(at: 1)))
    }

    private static func decode(_ s: String) -> String {
        s.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#039;", with: "'").replacingOccurrences(of: "&apos;", with: "'")
    }
}
