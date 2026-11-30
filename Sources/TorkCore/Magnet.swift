import Foundation

/// Utilities for parsing, normalizing, building, and merging BitTorrent magnet URIs.
public enum Magnet {
    public static let defaultTrackers: [String] = [
        "udp://tracker.opentrackr.org:1337/announce",
        "udp://open.stealth.si:80/announce",
        "udp://tracker.torrent.eu.org:451/announce",
        "udp://tracker.bittor.pw:1337/announce",
        "udp://public.popcorn-tracker.org:6969/announce",
        "udp://tracker.dler.org:6969/announce",
        "udp://exodus.desync.com:6969/announce",
        "udp://open.demonii.com:1337/announce"
    ]

    /// Extracts a normalized lowercase 40-char hex (or 32-char base32) infohash from a magnet URI or bare hash.
    public static func extractInfoHash(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if isHexInfoHash(trimmed) || isBase32InfoHash(trimmed) {
            return trimmed.lowercased()
        }
        guard trimmed.lowercased().hasPrefix("magnet:?"),
              let comps = URLComponents(string: trimmed),
              let items = comps.queryItems else {
            return nil
        }
        for item in items where item.name.lowercased() == "xt" {
            if let value = item.value?.lowercased(),
               value.hasPrefix("urn:btih:") {
                let hash = String(value.dropFirst("urn:btih:".count))
                if isHexInfoHash(hash) || isBase32InfoHash(hash) {
                    return hash
                }
            }
        }
        return nil
    }

    /// Extracts tracker announce URLs (`tr`) from a magnet URI.
    public static func extractTrackers(from magnet: String) -> [String] {
        guard let comps = URLComponents(string: magnet),
              let items = comps.queryItems else {
            return []
        }
        var seen = Set<String>()
        var result: [String] = []
        for item in items where item.name.lowercased() == "tr" {
            if let tr = item.value?.trimmingCharacters(in: .whitespacesAndNewlines),
               !tr.isEmpty,
               seen.insert(tr).inserted {
                result.append(tr)
            }
        }
        return result
    }

    /// Builds a clean magnet URI from an infoHash, display name, and deduplicated trackers.
    public static func build(infoHash: String, name: String, trackers: [String] = []) -> String {
        let cleanHash = infoHash.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var parts = ["magnet:?xt=urn:btih:\(cleanHash)"]
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty,
           let encodedName = trimmedName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            parts.append("dn=\(encodedName)")
        }

        let merged = mergeTrackers(trackers, defaultTrackers)
        for tr in merged {
            if let encoded = tr.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                parts.append("tr=\(encoded)")
            }
        }
        return parts.joined(separator: "&")
    }

    /// Merges multiple tracker lists preserving order and uniqueness.
    public static func mergeTrackers(_ lists: [String]...) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for list in lists {
            for raw in list {
                let tr = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !tr.isEmpty, seen.insert(tr).inserted {
                    out.append(tr)
                }
            }
        }
        return out
    }

    public static func isHexInfoHash(_ s: String) -> Bool {
        guard s.count == 40 else { return false }
        return s.unicodeScalars.allSatisfy {
            ("0"..."9").contains($0) || ("a"..."f").contains($0) || ("A"..."F").contains($0)
        }
    }

    public static func isBase32InfoHash(_ s: String) -> Bool {
        guard s.count == 32 else { return false }
        return s.unicodeScalars.allSatisfy {
            ("2"..."7").contains($0) || ("A"..."Z").contains($0) || ("a"..."z").contains($0)
        }
    }

    /// Formats byte counts in human-readable IEC units (e.g. `1.42 GiB`).
    public static func formatBytes(_ bytes: Int64) -> String {
        if bytes <= 0 { return "0 B" }
        let units = ["B", "KiB", "MiB", "GiB", "TiB"]
        var value = Double(bytes)
        var idx = 0
        while value >= 1024.0 && idx < units.count - 1 {
            value /= 1024.0
            idx += 1
        }
        if idx == 0 {
            return "\(bytes) B"
        }
        return String(format: "%.2f %@", value, units[idx])
    }

    /// Parses human-readable sizes like `"1.5 GiB"`, `"700 MB"`, `"302.8Mo"`, or `"1.1 Go"` into bytes.
    public static func parseHumanSize(_ text: String) -> Int64 {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let match = cleaned.range(of: #"([0-9]+(?:[.,][0-9]+)?)\s*([a-z]+)"#, options: .regularExpression) else {
            return 0
        }
        let slice = String(cleaned[match])
        let numChars = slice.prefix(while: { $0.isNumber || $0 == "." || $0 == "," })
        let unit = slice.dropFirst(numChars.count).trimmingCharacters(in: .whitespaces)
        guard let value = Double(String(numChars).replacingOccurrences(of: ",", with: ".")) else {
            return 0
        }
        let multiplier: Double
        switch unit {
        case "tib", "tb", "to": multiplier = 1024 * 1024 * 1024 * 1024
        case "gib", "gb", "go": multiplier = 1024 * 1024 * 1024
        case "mib", "mb", "mo": multiplier = 1024 * 1024
        case "kib", "kb", "ko": multiplier = 1024
        default: multiplier = 1
        }
        return Int64(value * multiplier)
    }
}
