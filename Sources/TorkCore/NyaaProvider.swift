import Foundation

/// Searches Nyaa via its RSS feed (`nyaa.si/?page=rss&q=...`).
public struct NyaaProvider: TorrentProvider {
    public let name: String = "nyaa"
    private let client: HTTPClient
    private let baseURL: String

    public init(client: HTTPClient = HTTPClient(), baseURL: String = "https://nyaa.si") {
        self.client = client
        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
    }

    public func supports(scope: SearchScope) -> Bool {
        scope == .all || scope == .books
    }

    public func search(query: String) async throws -> [TorrentResult] {
        try await search(query: query, scope: .all, page: 1)
    }

    public func search(query: String, scope: SearchScope) async throws -> [TorrentResult] {
        try await search(query: query, scope: scope, page: 1)
    }

    public func search(query: String, scope: SearchScope, page: Int) async throws -> [TorrentResult] {
        guard let url = Self.buildSearchURL(baseURL: baseURL, query: query, scope: scope, page: page) else {
            throw ProviderError.invalidURL
        }

        let data = try await client.getData(from: url)
        return try Self.decodeRSS(
            data: data,
            sourceName: name,
            defaultCategory: scope == .books ? "literature" : "anime"
        )
    }

    static func buildSearchURL(baseURL: String, query: String, scope: SearchScope, page: Int = 1) -> URL? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var comps = URLComponents(string: baseURL)
        var items = [URLQueryItem(name: "page", value: "rss")]
        if scope == .books {
            items.append(URLQueryItem(name: "c", value: "3_0"))
        }
        if page > 1 {
            items.append(URLQueryItem(name: "p", value: "\(page)"))
        }
        if !trimmed.isEmpty {
            items.append(URLQueryItem(name: "q", value: trimmed))
        }
        comps?.queryItems = items
        return comps?.url
    }

    static func decodeRSS(data: Data, sourceName: String = "nyaa", defaultCategory: String = "anime") throws -> [TorrentResult] {
        let delegate = NyaaRSSParserDelegate(sourceName: sourceName, defaultCategory: defaultCategory)
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.delegate = delegate
        guard parser.parse() else {
            throw ProviderError.invalidResponseFormat(parser.parserError?.localizedDescription ?? CoreL10n.t("err.xml"))
        }
        return delegate.results
    }
}

private final class NyaaRSSParserDelegate: NSObject, XMLParserDelegate {
    private let sourceName: String
    private let defaultCategory: String
    var results: [TorrentResult] = []

    private var inItem = false
    private var currentElement = ""
    private var currentText = ""

    private var title = ""
    private var seeders = 0
    private var leechers = 0
    private var sizeBytes: Int64 = 0
    private var infoHash = ""
    private var trusted = false

    init(sourceName: String, defaultCategory: String) {
        self.sourceName = sourceName
        self.defaultCategory = defaultCategory
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = elementName
        currentText = ""
        if elementName == "item" {
            inItem = true
            title = ""
            seeders = 0
            leechers = 0
            sizeBytes = 0
            infoHash = ""
            trusted = false
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inItem {
            currentText += string
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        guard inItem else { return }
        let value = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

        switch elementName {
        case "title":
            title = value
        case "seeders":
            seeders = Int(value) ?? 0
        case "leechers":
            leechers = Int(value) ?? 0
        case "size":
            sizeBytes = Magnet.parseHumanSize(value)
        case "infoHash":
            infoHash = value.lowercased()
        case "trusted":
            trusted = (value.lowercased() == "yes" || value == "1" || value.lowercased() == "true")
        case "item":
            inItem = false
            if !title.isEmpty && Magnet.isHexInfoHash(infoHash) {
                let magnet = Magnet.build(infoHash: infoHash, name: title)
                results.append(
                    TorrentResult(
                        title: title,
                        infoHash: infoHash,
                        magnet: magnet,
                        sizeBytes: sizeBytes,
                        seeders: seeders,
                        leechers: leechers,
                        source: sourceName,
                        trackers: Magnet.defaultTrackers,
                        category: defaultCategory,
                        trusted: trusted
                    )
                )
            }
        default:
            break
        }
    }
}
