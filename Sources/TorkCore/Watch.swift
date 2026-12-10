import Foundation

/// Recherche suivie : relancée régulièrement pour repérer les nouveaux épisodes ou les nouveaux fichiers.
public struct SavedWatch: Codable, Sendable, Identifiable, Equatable {
    public var id = UUID()
    public var query: String
    public var scope: String
    public var languages: [String]
    public var quality: String
    public var autoDownload = false
    public var seen: [String] = []
    /// Faux tant qu'aucune recherche n'a fixé ce qui existait déjà.
    public var primed = false

    public init(query: String, scope: SearchScope, languages: [String], quality: String) {
        self.query = query
        self.scope = scope.rawValue
        self.languages = languages
        self.quality = quality
    }

    public var searchScope: SearchScope { SearchScope(rawValue: scope) ?? .all }
}

public enum WatchMatcher {
    /// « s02e05 » pour un épisode, nil sinon.
    public static func episodeKey(_ title: String) -> String? {
        let pattern = #"(?i)(?<![a-z0-9])(?:s(\d{1,2})[ ._-]?e(\d{1,3})|(\d{1,2})x(\d{2,3}))(?![a-z0-9])"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: title, range: NSRange(title.startIndex..., in: title)) else { return nil }
        let numbers = (1...4).compactMap { index in
            Range(match.range(at: index), in: title).flatMap { Int(title[$0]) }
        }
        guard numbers.count == 2 else { return nil }
        return String(format: "s%02de%02d", numbers[0], numbers[1])
    }

    private static func words(_ text: String) -> Set<String> {
        Set(text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }.map(String.init))
    }

    /// Un résultat par épisode (ou par fichier hors séries), le mieux partagé, parmi ceux pas encore vus.
    public static func newItems(_ results: [TorrentResult], watch: SavedWatch) -> [(key: String, result: TorrentResult)] {
        let wanted = words(watch.query)
        var best: [String: TorrentResult] = [:]
        for result in results where result.seeders > 0 && wanted.isSubset(of: words(result.title)) {
            let episode = episodeKey(result.title)
            if watch.searchScope == .series, episode == nil { continue }
            let key = episode ?? result.infoHash
            if watch.seen.contains(key) { continue }
            if let current = best[key], current.seeders >= result.seeders { continue }
            best[key] = result
        }
        return best.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }
}
