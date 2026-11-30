import Foundation

/// A single torrent search result returned by a provider or merged across providers.
public struct TorrentResult: Sendable, Equatable, Codable, Identifiable {
    public var id: String { infoHash.isEmpty ? magnet : infoHash }

    public var title: String
    public var infoHash: String
    public var magnet: String
    public var sizeBytes: Int64
    public var seeders: Int
    public var leechers: Int
    public var source: String
    public var sources: [String]
    public var trackers: [String]
    public var category: String?
    public var trusted: Bool
    public var score: Double
    public var tags: [String]

    public init(
        title: String,
        infoHash: String,
        magnet: String,
        sizeBytes: Int64,
        seeders: Int,
        leechers: Int,
        source: String,
        sources: [String]? = nil,
        trackers: [String] = [],
        category: String? = nil,
        trusted: Bool = false,
        score: Double = 0,
        tags: [String] = []
    ) {
        self.title = title
        self.infoHash = infoHash.lowercased()
        self.magnet = magnet
        self.sizeBytes = max(0, sizeBytes)
        self.seeders = max(0, seeders)
        self.leechers = max(0, leechers)
        self.source = source
        self.sources = sources ?? [source]
        self.trackers = trackers
        self.category = category
        self.trusted = trusted
        self.score = score
        self.tags = tags
    }
}

/// Language filter options applicable across all search scopes and file types.
public enum LanguageFilter: String, CaseIterable, Identifiable, Sendable, Hashable {
    case french = "Français"
    case english = "Anglais"

    public var id: String { rawValue }
}

/// Aggregated search outcome including ranked results and per-provider diagnostics.
public struct SearchReport: Sendable {
    public let query: String
    public let results: [TorrentResult]
    public let providerErrors: [String: String]
    public let durationMs: Int

    public init(
        query: String,
        results: [TorrentResult],
        providerErrors: [String: String],
        durationMs: Int
    ) {
        self.query = query
        self.results = results
        self.providerErrors = providerErrors
        self.durationMs = durationMs
    }
}

/// Health check status for a single provider.
public struct DoctorCheck: Sendable {
    public let provider: String
    public let ok: Bool
    public let latencyMs: Int
    public let sampleCount: Int
    public let error: String?

    public init(provider: String, ok: Bool, latencyMs: Int, sampleCount: Int, error: String? = nil) {
        self.provider = provider
        self.ok = ok
        self.latencyMs = latencyMs
        self.sampleCount = sampleCount
        self.error = error
    }
}

public enum ProviderError: Error, LocalizedError, Sendable {
    case invalidURL
    case httpStatus(Int)
    case blocked
    case invalidResponseFormat(String)
    case allMirrorsFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid request URL"
        case .httpStatus(let code):
            return "HTTP \(code)"
        case .blocked:
            return "Blocked by anti-bot challenge"
        case .invalidResponseFormat(let detail):
            return "Invalid response format: \(detail)"
        case .allMirrorsFailed(let detail):
            return "All mirrors failed (\(detail))"
        }
    }
}

/// Decodes JSON fields that may arrive as either a JSON number or a stringified number.
public struct FlexibleInt: Decodable, Sendable {
    public let value: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int.self) {
            self.value = intVal
        } else if let strVal = try? container.decode(String.self),
                  let parsed = Int(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            self.value = parsed
        } else {
            self.value = 0
        }
    }
}

/// Decodes JSON fields that may arrive as either a JSON Int64 or a stringified Int64.
public struct FlexibleInt64: Decodable, Sendable {
    public let value: Int64

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intVal = try? container.decode(Int64.self) {
            self.value = intVal
        } else if let strVal = try? container.decode(String.self),
                  let parsed = Int64(strVal.trimmingCharacters(in: .whitespacesAndNewlines)) {
            self.value = parsed
        } else {
            self.value = 0
        }
    }
}
