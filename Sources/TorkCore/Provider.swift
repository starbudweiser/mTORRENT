import Foundation

/// Search scope targeting either all torrent categories or a specific media section.
public enum SearchScope: String, CaseIterable, Identifiable, Sendable {
    case all = "Général"
    case movies = "Films"
    case series = "Séries TV"
    case documentaries = "Documentaires"
    case tvShows = "Émissions TV"
    case pcGames = "Jeux PC"
    case macGames = "Jeux Mac"
    case books = "Livres, BD & Audio"
    case android = "Android (APK)"

    public var id: String { rawValue }
}

/// A searchable torrent index provider.
public protocol TorrentProvider: Sendable {
    var name: String { get }
    func search(query: String) async throws -> [TorrentResult]
    func search(query: String, scope: SearchScope) async throws -> [TorrentResult]
    func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult]
    func supports(scope: SearchScope) -> Bool
}

public extension TorrentProvider {
    func supports(scope: SearchScope) -> Bool { true }

    func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        try await search(query: query)
    }

    func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult] {
        try await search(query: query, scope: scope)
    }
}

/// Shared HTTP client wrapper for provider requests.
public struct HTTPClient: Sendable {
    private let session: URLSession

    public init(timeoutSeconds: TimeInterval = 6) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = timeoutSeconds + 2
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15",
            "Accept": "application/json, application/xml, text/xml, text/html, */*"
        ]
        self.session = URLSession(configuration: config)
    }

    public func getData(from url: URL) async throws -> Data {
        let (data, _) = try await getDataAndFinalURL(from: url)
        return data
    }

    public func getDataAndFinalURL(from url: URL) async throws -> (Data, URL) {
        let (data, response) = try await session.data(from: url)
        let finalURL = try validateResponse(response, data: data, fallbackURL: url)
        return (data, finalURL)
    }

    public func postJSON(to url: URL, body: Data) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        _ = try validateResponse(response, data: data, fallbackURL: url)
        return data
    }

    private func validateResponse(_ response: URLResponse, data: Data, fallbackURL: URL) throws -> URL {
        guard let http = response as? HTTPURLResponse else {
            throw ProviderError.invalidResponseFormat(CoreL10n.t("err.nonHTTP"))
        }
        if http.statusCode == 403 || http.statusCode == 429 || http.statusCode == 503 {
            let preview = String(data: data.prefix(512), encoding: .utf8)?.lowercased() ?? ""
            if preview.contains("cloudflare") || preview.contains("just a moment") {
                throw ProviderError.blocked
            }
        }
        guard (200..<300).contains(http.statusCode) else {
            throw ProviderError.httpStatus(http.statusCode)
        }
        return http.url ?? fallbackURL
    }
}
