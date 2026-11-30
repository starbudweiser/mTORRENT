import Foundation

/// Resolves French / VOSTFR trailer URLs for movie/video releases.
public enum TrailerService {
    private static let noiseStripRegex = try! NSRegularExpression(
        pattern: #"(?i)\b(2160p|1080p|720p|480p|4k|uhd|hdr(?:10\+?)?|dv|dolby\.?vision|web-?dl|webrip|web|blu-?ray|bdrip|brrip|hdrip|dvdrip|hdtv|remux|x264|x265|h\.?264|h\.?265|hevc|avc|av1|aac|ac3|eac3|dts(?:-hd)?|truehd|atmos|multi|french|truefrench|subfrench|vff|vfq|vf2|vf|vostfr|eng|english|ad|proper|repack|extended|unrated|directors\.?cut|final|s\d{1,2}e\d{1,2}|s\d{1,2})\b.*$"#
    )
    private static let videoIDRegex = try! NSRegularExpression(pattern: #""videoId":"([A-Za-z0-9_-]{11})""#)
    private static let nonVideoTags: Set<String> = ["EPUB", "PDF", "MOBI", "AZW3", "CBZ", "CBR", "DJVU", "MP3", "M4B", "FLAC", "Audio"]
    private static let nonVideoCategories: Set<String> = ["401", "402", "601", "602", "102", "literature"]

    /// Extracts a clean searchable title (preserving release year if present) from a torrent release name.
    public static func cleanMovieTitle(from releaseTitle: String) -> String {
        let spaced = releaseTitle
            .replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "[", with: " ")
            .replacingOccurrences(of: "]", with: " ")
            .replacingOccurrences(of: "(", with: " ")
            .replacingOccurrences(of: ")", with: " ")

        let range = NSRange(spaced.startIndex..<spaced.endIndex, in: spaced)
        let stripped = noiseStripRegex.stringByReplacingMatches(in: spaced, range: range, withTemplate: "")
        return stripped
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Returns true if the result appears to be a movie or video suitable for trailer lookup.
    public static func isLikelyMovie(_ item: TorrentResult, scope: SearchScope) -> Bool {
        if scope == .books || scope == .pcGames || scope == .macGames {
            return false
        }
        if let cat = item.category?.lowercased(), nonVideoCategories.contains(cat) {
            return false
        }
        if !nonVideoTags.isDisjoint(with: item.tags) {
            return false
        }
        return true
    }

    /// Represents a resolved trailer ready for ad-free native `AVPlayer` HLS playback or `WKWebView` fallback.
    public struct TrailerResult: Sendable {
        public let cleanTitle: String
        public let streamURL: URL?
        public let streamHeaders: [String: String]
        public let embedHTML: String?
        public let baseURL: URL?
        public let embedURL: URL
        public let watchURL: URL
    }

    private struct DailymotionResponse: Decodable, Sendable {
        let list: [DailymotionItem]?
    }

    private struct DailymotionItem: Decodable, Sendable {
        let id: String
        let title: String?
        let embed_url: String?
        let url: String?
    }

    private struct DailymotionMetadata: Decodable, Sendable {
        struct QualityStream: Decodable, Sendable {
            let type: String?
            let url: String?
        }
        struct Qualities: Decodable, Sendable {
            let auto: [QualityStream]?
        }
        let qualities: Qualities?
    }

    private static let playerUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    /// Searches Dailymotion (direct ad-free HLS stream first, Referer-safe iframe fallback), falling back to YouTube watch page.
    public static func findTrailer(
        for releaseTitle: String,
        client: HTTPClient = HTTPClient()
    ) async throws -> TrailerResult {
        let clean = cleanMovieTitle(from: releaseTitle)
        let baseTitle = clean.isEmpty ? releaseTitle : clean

        let dmQueries = [
            "\(baseTitle) bande annonce vf",
            "\(baseTitle) bande annonce vostfr",
            "\(baseTitle) bande annonce",
            "\(baseTitle) trailer"
        ]

        for query in dmQueries {
            if let dm = try? await searchDailymotion(query: query, baseTitle: baseTitle, client: client) {
                let hls = try? await fetchDailymotionStream(videoID: dm.id)
                return TrailerResult(
                    cleanTitle: baseTitle,
                    streamURL: hls?.url,
                    streamHeaders: hls?.headers ?? [:],
                    embedHTML: buildDailymotionEmbedHTML(videoID: dm.id),
                    baseURL: URL(string: "https://www.dailymotion.com"),
                    embedURL: dm.embedURL,
                    watchURL: dm.watchURL
                )
            }
        }

        // Fallback: YouTube watch page (avoids YouTube Error 152-4 / 153 embed blocks)
        let ytQueries = [
            "\(baseTitle) bande annonce vf vostfr",
            "\(baseTitle) trailer vostfr"
        ]
        for query in ytQueries {
            let candidates = (try? await searchVideoIDs(query: query, client: client)) ?? []
            if let videoID = candidates.first,
               let watchURL = URL(string: "https://www.youtube.com/watch?v=\(videoID)") {
                return TrailerResult(
                    cleanTitle: baseTitle,
                    streamURL: nil,
                    streamHeaders: [:],
                    embedHTML: nil,
                    baseURL: nil,
                    embedURL: watchURL,
                    watchURL: watchURL
                )
            }
        }

        let encoded = "\(baseTitle) bande annonce vf vostfr".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? baseTitle
        let fallbackSearch = URL(string: "https://www.dailymotion.com/search/\(encoded)/videos")!
        return TrailerResult(
            cleanTitle: baseTitle,
            streamURL: nil,
            streamHeaders: [:],
            embedHTML: nil,
            baseURL: nil,
            embedURL: fallbackSearch,
            watchURL: fallbackSearch
        )
    }

    private static func fetchDailymotionStream(videoID: String) async throws -> (url: URL, headers: [String: String])? {
        guard let metaURL = URL(string: "https://www.dailymotion.com/player/metadata/video/\(videoID)") else {
            return nil
        }
        var request = URLRequest(url: metaURL)
        request.timeoutInterval = 10
        request.setValue(playerUserAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.dailymotion.com/", forHTTPHeaderField: "Referer")
        request.setValue("https://www.dailymotion.com", forHTTPHeaderField: "Origin")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            return nil
        }

        let decoded = try JSONDecoder().decode(DailymotionMetadata.self, from: data)
        guard let rawURL = decoded.qualities?.auto?.first?.url,
              let streamURL = URL(string: rawURL) else {
            return nil
        }

        var headerFields: [String: String] = [
            "User-Agent": playerUserAgent,
            "Referer": "https://www.dailymotion.com/",
            "Origin": "https://www.dailymotion.com"
        ]
        if let allHeaders = http.allHeaderFields as? [String: String] {
            let cookies = HTTPCookie.cookies(withResponseHeaderFields: allHeaders, for: metaURL)
            if !cookies.isEmpty {
                headerFields["Cookie"] = cookies.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
            }
        }
        return (streamURL, headerFields)
    }

    private static func buildDailymotionEmbedHTML(videoID: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8" />
          <meta name="referrer" content="origin" />
          <style>
            html, body { margin: 0; padding: 0; width: 100%; height: 100%; background: #000; overflow: hidden; }
            iframe { width: 100%; height: 100%; border: 0; }
          </style>
        </head>
        <body>
          <iframe
            src="https://geo.dailymotion.com/player.html?video=\(videoID)&autoplay=1"
            allow="autoplay; fullscreen; picture-in-picture"
            allowfullscreen>
          </iframe>
        </body>
        </html>
        """
    }

    private static func searchVideoIDs(query: String, client: HTTPClient) async throws -> [String] {
        var comps = URLComponents(string: "https://www.youtube.com/results")
        comps?.queryItems = [URLQueryItem(name: "search_query", value: query)]
        guard let url = comps?.url else { return [] }

        let data = try await client.getData(from: url)
        guard let html = String(data: data, encoding: .utf8) else { return [] }
        let nsHTML = html as NSString
        let matches = videoIDRegex.matches(in: html, range: NSRange(location: 0, length: nsHTML.length))
        var seen = Set<String>()
        var ids: [String] = []
        for match in matches where match.numberOfRanges >= 2 {
            let id = nsHTML.substring(with: match.range(at: 1))
            if seen.insert(id).inserted {
                ids.append(id)
                if ids.count >= 6 { break }
            }
        }
        return ids
    }

    private static func searchDailymotion(
        query: String,
        baseTitle: String,
        client: HTTPClient
    ) async throws -> (id: String, embedURL: URL, watchURL: URL)? {
        var comps = URLComponents(string: "https://api.dailymotion.com/videos")
        comps?.queryItems = [
            URLQueryItem(name: "search", value: query),
            URLQueryItem(name: "limit", value: "8"),
            URLQueryItem(name: "fields", value: "id,title,embed_url,url")
        ]
        guard let url = comps?.url else { return nil }
        let data = try await client.getData(from: url)
        let decoded = try JSONDecoder().decode(DailymotionResponse.self, from: data)
        guard let list = decoded.list, !list.isEmpty else { return nil }

        let titleTokens = normalizedTokens(from: baseTitle).filter { token in
            // Ignore standalone 4-digit years when checking required title match
            !(token.count == 4 && Int(token) != nil)
        }

        var bestItem: DailymotionItem?
        var bestScore = Int.min

        for item in list {
            let itemTitle = (item.title ?? "").folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            if !titleTokens.isEmpty {
                let matchedTokens = titleTokens.filter { itemTitle.contains($0) }.count
                if matchedTokens == 0 { continue }
            }

            var score = 0
            if !titleTokens.isEmpty {
                let matched = titleTokens.filter { itemTitle.contains($0) }.count
                score += matched * 20
            }
            if itemTitle.contains("vf") || itemTitle.contains("(fr)") || itemTitle.contains("french") { score += 15 }
            if itemTitle.contains("vostfr") { score += 12 }
            if itemTitle.contains("bande annonce") || itemTitle.contains("bande-annonce") { score += 10 }
            if itemTitle.contains("trailer") { score += 6 }
            if itemTitle.contains("(tr)") || itemTitle.contains("(es)") || itemTitle.contains("(de)") || itemTitle.contains("dublado") { score -= 25 }
            if itemTitle.contains("reaction") || itemTitle.contains("review") || itemTitle.contains("explained") { score -= 20 }

            if score > bestScore {
                bestScore = score
                bestItem = item
            }
        }

        guard let chosen = bestItem,
              let embedStr = chosen.embed_url,
              let embedURL = URL(string: embedStr) else {
            return nil
        }
        let watchURL = chosen.url.flatMap(URL.init(string:)) ?? embedURL
        return (chosen.id, embedURL, watchURL)
    }

    private static func normalizedTokens(from text: String) -> [String] {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
        let parts = folded.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 3 }
        return parts.isEmpty ? folded.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty } : parts
    }
}
