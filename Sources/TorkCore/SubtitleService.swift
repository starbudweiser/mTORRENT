import Foundation

public struct SubtitleLanguage: Sendable, Identifiable, Hashable {
    /// Code OpenSubtitles (3 lettres).
    public let id: String
    /// Code mis dans le nom du fichier.
    public let code: String
    public let name: String

    public static let main: [SubtitleLanguage] = [
        .init(id: "fre", code: "fr", name: "Français"), .init(id: "eng", code: "en", name: "English"),
        .init(id: "ita", code: "it", name: "Italiano"), .init(id: "spa", code: "es", name: "Español"),
        .init(id: "ger", code: "de", name: "Deutsch"), .init(id: "por", code: "pt", name: "Português")
    ]
    public static let others: [SubtitleLanguage] = [
        .init(id: "pob", code: "pt-BR", name: "Português (Brasil)"), .init(id: "dut", code: "nl", name: "Nederlands"),
        .init(id: "pol", code: "pl", name: "Polski"), .init(id: "swe", code: "sv", name: "Svenska"),
        .init(id: "rus", code: "ru", name: "Русский"), .init(id: "ell", code: "el", name: "Ελληνικά"),
        .init(id: "tur", code: "tr", name: "Türkçe"), .init(id: "ara", code: "ar", name: "العربية"),
        .init(id: "jpn", code: "ja", name: "日本語"), .init(id: "chi", code: "zh", name: "中文")
    ]
    public static var all: [SubtitleLanguage] { main + others }
}

public struct Subtitle: Sendable, Identifiable, Equatable {
    public let id: String
    public let language: String
    public let name: String
    public let downloads: Int
    public let hearingImpaired: Bool
    /// Fait pour ce fichier exact (empreinte identique).
    public let matchesFile: Bool
    public let format: String
    public let encoding: String
    public let url: URL
}

/// Recherche et téléchargement de sous-titres sur OpenSubtitles (accès sans clé).
public enum SubtitleService {
    public static let videoExtensions: Set<String> = ["mkv", "mp4", "avi", "m4v", "mov", "wmv", "ts", "webm", "mpg", "mpeg"]
    private static let userAgent = "mTORRENT v1.2"

    public static func isVideo(_ path: String) -> Bool {
        videoExtensions.contains((path as NSString).pathExtension.lowercased())
    }

    /// Titre recherché, et saison / épisode pour une série.
    public static func query(for fileName: String) -> (title: String, season: Int?, episode: Int?) {
        let base = (fileName as NSString).lastPathComponent
        let stem = isVideo(base) ? (base as NSString).deletingPathExtension : base
        guard let key = WatchMatcher.episodeKey(stem),
              let marker = stem.range(of: #"(?i)(?<![a-z0-9])(s\d{1,2}[ ._-]?e\d{1,3}|\d{1,2}x\d{2,3})"#, options: .regularExpression)
        else { return (TrailerService.cleanMovieTitle(from: stem), nil, nil) }
        let numbers = key.dropFirst().split(separator: "e").compactMap { Int($0) }
        let title = TrailerService.cleanMovieTitle(from: String(stem[..<marker.lowerBound]))
            .trimmingCharacters(in: CharacterSet(charactersIn: " -"))
        return (title, numbers.first, numbers.last)
    }

    /// Empreinte OpenSubtitles : taille + somme des mots de 64 bits des premiers et derniers 64 Ko.
    public static func hash(of url: URL) -> (hash: String, size: UInt64)? {
        let chunk = 65_536
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd(), size >= UInt64(chunk) else { return nil }
        var sum = size
        for offset in [0, size - UInt64(chunk)] {
            guard (try? handle.seek(toOffset: offset)) != nil,
                  let data = try? handle.read(upToCount: chunk), data.count == chunk else { return nil }
            data.withUnsafeBytes { buffer in
                for index in stride(from: 0, to: chunk, by: 8) {
                    sum &+= UInt64(littleEndian: buffer.loadUnaligned(fromByteOffset: index, as: UInt64.self))
                }
            }
        }
        return (String(format: "%016llx", sum), size)
    }

    /// Le service exige les paramètres dans l'ordre alphabétique et en minuscules.
    static func searchURL(_ parameters: [String: String]) -> URL? {
        let path = parameters.sorted { $0.key < $1.key }.map { key, value in
            let encoded = value.lowercased().addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
            return "\(key)-\(encoded)"
        }.joined(separator: "/")
        return URL(string: "https://rest.opensubtitles.org/search/\(path)")
    }

    private static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw ProviderError.httpStatus(status) }
        return data
    }

    /// Résultats d'une vidéo dans une langue : ceux faits pour le fichier d'abord, puis les plus téléchargés.
    public static func search(fileName: String, file: URL?, language: String) async throws -> [Subtitle] {
        var found: [Subtitle] = []
        if let file, let fingerprint = hash(of: file),
           let url = searchURL(["moviebytesize": String(fingerprint.size), "moviehash": fingerprint.hash, "sublanguageid": language]) {
            found += (try? decode(await fetch(url), matched: true)) ?? []
        }
        let query = query(for: fileName)
        var parameters = ["query": query.title, "sublanguageid": language]
        if let season = query.season, let episode = query.episode {
            parameters["season"] = String(season)
            parameters["episode"] = String(episode)
        }
        guard let url = searchURL(parameters) else { throw ProviderError.invalidURL }
        found += try decode(await fetch(url), matched: false)
        var seen = Set<String>()
        let unique = found.filter { seen.insert($0.id).inserted }
        return Array(unique.sorted {
            $0.matchesFile != $1.matchesFile ? $0.matchesFile : $0.downloads > $1.downloads
        }.prefix(15))
    }

    static func decode(_ data: Data, matched: Bool) throws -> [Subtitle] {
        struct Item: Decodable {
            let IDSubtitleFile: String
            let SubLanguageID: String
            let SubFileName: String?
            let SubDownloadsCnt: String?
            let SubHearingImpaired: String?
            let SubFormat: String?
            let SubEncoding: String?
            let SubDownloadLink: String
        }
        return try JSONDecoder().decode([Item].self, from: data).compactMap { item in
            guard let url = URL(string: item.SubDownloadLink), url.scheme == "https" else { return nil }
            return Subtitle(
                id: item.IDSubtitleFile,
                language: item.SubLanguageID,
                name: ((item.SubFileName ?? item.IDSubtitleFile) as NSString).deletingPathExtension,
                downloads: Int(item.SubDownloadsCnt ?? "") ?? 0,
                hearingImpaired: item.SubHearingImpaired == "1",
                matchesFile: matched,
                format: item.SubFormat?.lowercased() ?? "srt",
                encoding: item.SubEncoding ?? "",
                url: url
            )
        }
    }

    /// « film.fr.srt » à côté de la vidéo, sans jamais écraser un fichier.
    public static func destination(video: URL, language: String, format: String) -> URL {
        let code = SubtitleLanguage.all.first { $0.id == language }?.code ?? language
        let safeFormat = ["srt", "sub", "ass", "ssa", "vtt"].contains(format) ? format : "srt"
        let stem = video.deletingPathExtension().lastPathComponent
        let folder = video.deletingLastPathComponent()
        var url = folder.appendingPathComponent("\(stem).\(code).\(safeFormat)")
        var number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(stem).\(code).\(number).\(safeFormat)")
            number += 1
        }
        return url
    }

    /// Les anciens fichiers sont souvent en CP1252 ou similaire : réécrits en UTF-8.
    static func utf8(_ data: Data, declared: String) -> Data {
        if String(data: data, encoding: .utf8) != nil { return data }
        let cf = CFStringConvertIANACharSetNameToEncoding(declared as CFString)
        let encoding: String.Encoding = cf == kCFStringEncodingInvalidId
            ? .windowsCP1252
            : String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
        return String(data: data, encoding: encoding).map { Data($0.utf8) } ?? data
    }

    public static func download(_ subtitle: Subtitle, for video: URL) async throws -> URL {
        let archive = FileManager.default.temporaryDirectory.appendingPathComponent("mtorrent-sub-\(UUID().uuidString).gz")
        defer { try? FileManager.default.removeItem(at: archive) }
        try await fetch(subtitle.url).write(to: archive)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/gunzip")
        process.arguments = ["-c", archive.path]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, !data.isEmpty else {
            throw ProviderError.invalidResponseFormat("gzip")
        }

        let target = destination(video: video, language: subtitle.language, format: subtitle.format)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try utf8(data, declared: subtitle.encoding).write(to: target, options: .withoutOverwriting)
        return target
    }
}
