import Foundation

/// Supported torrent portals for per-portal category browsing.
public enum PortalSource: String, CaseIterable, Identifiable, Sendable {
    case knaben = "knaben"
    case torrent9 = "torrent9"
    case tpb = "tpb"
    case yts = "yts"
    case nyaa = "nyaa"
    case torrentCSV = "torrentcsv"
    case theRARBG = "therarbg"
    case bitSearch = "bitsearch"
    case torrentDownloads = "torrentdownloads"
    case oxTorrent = "oxtorrent"
    case limeTorrents = "limetorrents"
    case bt4g = "bt4g"
    case rutor = "rutor"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .knaben: return "Knaben"
        case .torrent9: return "Torrent9"
        case .tpb: return "TPB"
        case .yts: return "YTS"
        case .nyaa: return "Nyaa"
        case .torrentCSV: return "TorrentCSV"
        case .theRARBG: return "TheRARBG"
        case .bitSearch: return "BitSearch"
        case .torrentDownloads: return "TorrentDL"
        case .oxTorrent: return "OxTorrent"
        case .limeTorrents: return "LimeTorrents"
        case .bt4g: return "BT4G"
        case .rutor: return "Rutor"
        }
    }

    public var supportedScopes: [SearchScope] {
        switch self {
        case .knaben:
            return SearchScope.allCases
        case .torrent9:
            return [.all, .movies, .series, .documentaries, .tvShows, .pcGames, .books]
        case .tpb:
            return [.all, .movies, .series, .documentaries, .tvShows, .android]
        case .yts:
            return [.all, .movies]
        case .nyaa:
            return [.all, .books]
        case .torrentCSV, .theRARBG, .bitSearch, .torrentDownloads, .limeTorrents, .bt4g, .rutor:
            return [.android]
        case .oxTorrent:
            return [.books]
        }
    }
}

/// Fans out searches across configured providers, collects errors, deduplicates, and ranks results.
public struct Aggregator: Sendable {
    public let providers: [any TorrentProvider]

    public init(providers: [any TorrentProvider] = Aggregator.defaultProviders()) {
        self.providers = providers
    }

    public static func defaultProviders(client: HTTPClient = HTTPClient()) -> [any TorrentProvider] {
        [
            KnabenProvider(client: client),
            Torrent9Provider(client: client),
            PirateBayProvider(client: client),
            YTSProvider(client: client),
            NyaaProvider(client: client),
            TorrentCSVProvider(client: client),
            TheRARBGProvider(client: client),
            BitSearchProvider(client: client),
            TorrentDownloadsProvider(client: client),
            OxTorrentProvider(client: client),
            LimeTorrentsProvider(client: client),
            BT4GProvider(client: client),
            RutorProvider(client: client)
        ]
    }

    public func search(
        query: String,
        scope: SearchScope = .all,
        languages: Set<LanguageFilter> = []
    ) async -> SearchReport {
        let start = DispatchTime.now()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var allResults: [TorrentResult] = []
        var errors: [String: String] = [:]
        let activeProviders = providers.filter { $0.supports(scope: scope) }

        let lowerQuery = trimmed.lowercased()
        let needsFrenchBoost = languages.contains(.french)
            && !trimmed.isEmpty
            && !lowerQuery.contains("french")
            && !lowerQuery.contains("vff")
            && !lowerQuery.contains("vostfr")
        let needsDocBoost = scope == .documentaries
            && !trimmed.isEmpty
            && !lowerQuery.contains("documentary")
            && !lowerQuery.contains("documentaire")

        await withTaskGroup(of: (String, Bool, Result<[TorrentResult], Error>).self) { group in
            for provider in activeProviders {
                group.addTask {
                    do {
                        let items = try await provider.search(query: trimmed, scope: scope)
                        return (provider.name, true, .success(items))
                    } catch {
                        return (provider.name, true, .failure(error))
                    }
                }

                if needsFrenchBoost && (provider.name == "knaben" || (provider.name == "tpb" && scope != .books)) {
                    let frenchQuery = "\(trimmed) french"
                    group.addTask {
                        do {
                            let items = try await provider.search(query: frenchQuery, scope: scope)
                            return (provider.name, false, .success(items))
                        } catch {
                            return (provider.name, false, .failure(error))
                        }
                    }
                }

                if needsDocBoost && provider.name == "knaben" {
                    let docQuery = "\(trimmed) documentary"
                    group.addTask {
                        do {
                            let items = try await provider.search(query: docQuery, scope: scope)
                            return (provider.name, false, .success(items))
                        } catch {
                            return (provider.name, false, .failure(error))
                        }
                    }
                }
            }

            for await (name, isPrimary, outcome) in group {
                switch outcome {
                case .success(let items):
                    allResults.append(contentsOf: items)
                case .failure(let err):
                    if isPrimary {
                        errors[name] = err.localizedDescription
                    }
                }
            }
        }

        let ranked = Ranker.mergeAndRank(allResults, query: trimmed, scope: scope)
        let elapsedNs = DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds
        let durationMs = Int(elapsedNs / 1_000_000)

        return SearchReport(
            query: trimmed,
            results: ranked,
            providerErrors: errors,
            durationMs: durationMs
        )
    }

    /// Browses top/latest torrents for a single portal and category without a text query.
    public func browse(portal: PortalSource, scope: SearchScope, page: Int = 1) async -> SearchReport {
        let start = DispatchTime.now()
        var errors: [String: String] = [:]
        var items: [TorrentResult] = []

        if let provider = providers.first(where: { $0.name == portal.rawValue }) {
            do {
                let raw = try await provider.search(query: "", scope: scope, page: page)
                items = Self.filterBrowseItems(raw, scope: scope, portal: portal)
            } catch {
                errors[provider.name] = error.localizedDescription
            }
        }

        let ranked = Ranker.mergeAndRank(items, query: "", scope: scope)
        let elapsedNs = DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds
        let durationMs = Int(elapsedNs / 1_000_000)

        return SearchReport(
            query: "",
            results: ranked,
            providerErrors: errors,
            durationMs: durationMs
        )
    }

    private static let episodeRegex = try! NSRegularExpression(pattern: #"(?i)\bS\d{1,2}E\d{1,2}\b"#)
    private static let seriesRegex = try! NSRegularExpression(pattern: #"(?i)\b(S\d{1,2}(?:E\d{1,2})?|saison|season|complete|episode)\b"#)

    private static func filterBrowseItems(_ items: [TorrentResult], scope: SearchScope, portal: PortalSource) -> [TorrentResult] {
        items.filter { item in
            let title = item.title
            let lower = title.lowercased()
            let range = NSRange(title.startIndex..<title.endIndex, in: title)

            switch scope {
            case .all, .android:
                return true
            case .movies:
                return episodeRegex.firstMatch(in: title, range: range) == nil
            case .series:
                return seriesRegex.firstMatch(in: title, range: range) != nil
                    || item.category == "205" || item.category == "208" || item.category == "212"
            case .documentaries:
                return true
            case .tvShows:
                if portal == .tpb {
                    return episodeRegex.firstMatch(in: title, range: range) == nil
                }
                return true
            case .pcGames:
                return !lower.contains("macos") && !lower.contains("osx")
            case .macGames:
                return lower.contains("mac") || lower.contains("osx") || lower.contains("dmg") || item.category == "402"
            case .books:
                if portal == .torrent9 || portal == .nyaa || portal == .oxTorrent { return true }
                let tags = Ranker.extractTags(from: title)
                let bookTags: Set<String> = ["EPUB", "PDF", "MOBI", "AZW3", "CBZ", "CBR", "DJVU", "MP3", "M4B", "FLAC", "Audio"]
                if !bookTags.isDisjoint(with: tags) { return true }
                let catLower = (item.category ?? "").lowercased()
                return catLower.contains("book") || catLower.contains("audio") || catLower.contains("comic") || item.category == "601" || item.category == "602" || item.category == "102"
            }
        }
    }

    /// Runs a live connectivity check against each provider.
    public func doctor() async -> [DoctorCheck] {
        await withTaskGroup(of: DoctorCheck.self) { group in
            for provider in providers {
                group.addTask {
                    let start = DispatchTime.now()
                    do {
                        let items = try await provider.search(query: "ubuntu")
                        let elapsed = Int((DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000)
                        return DoctorCheck(
                            provider: provider.name,
                            ok: true,
                            latencyMs: elapsed,
                            sampleCount: items.count
                        )
                    } catch {
                        let elapsed = Int((DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000)
                        return DoctorCheck(
                            provider: provider.name,
                            ok: false,
                            latencyMs: elapsed,
                            sampleCount: 0,
                            error: error.localizedDescription
                        )
                    }
                }
            }

            var checks: [DoctorCheck] = []
            for await check in group {
                checks.append(check)
            }
            return checks.sorted { $0.provider < $1.provider }
        }
    }
}
