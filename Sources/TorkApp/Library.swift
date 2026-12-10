import Foundation
import Observation
import TorkCore

struct DownloadRecord: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var date: Date
}

/// Historique, recherches suivies et livres en attente d'envoi, dans `library.json`.
@MainActor
@Observable
final class Library {
    private struct Content: Codable {
        var searches: [String] = []
        var downloads: [DownloadRecord] = []
        var watches: [SavedWatch] = []
        var pendingBooks: [String] = []
    }

    private var content: Content {
        didSet { save() }
    }

    @ObservationIgnored private let fileURL: URL

    init() {
        fileURL = TransmissionEngine.appSupportDirectory().appendingPathComponent("library.json")
        content = (try? Data(contentsOf: fileURL)).flatMap { try? JSONDecoder().decode(Content.self, from: $0) } ?? Content()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(content).write(to: fileURL, options: .atomic)
    }

    var searches: [String] { content.searches }
    var downloads: [DownloadRecord] { content.downloads }
    var watches: [SavedWatch] { content.watches }
    var pendingBooks: [String] { content.pendingBooks }

    func recordSearch(_ query: String) {
        var list = content.searches.filter { $0.caseInsensitiveCompare(query) != .orderedSame }
        list.insert(query, at: 0)
        content.searches = Array(list.prefix(20))
    }

    func recordDownload(_ result: TorrentResult) {
        var list = content.downloads.filter { $0.id != result.id }
        list.insert(DownloadRecord(id: result.id, title: result.title, date: Date()), at: 0)
        content.downloads = Array(list.prefix(500))
    }

    func hasDownloaded(_ id: String) -> Bool { content.downloads.contains { $0.id == id } }

    func clearHistory() {
        content.searches = []
        content.downloads = []
    }

    func add(_ watch: SavedWatch) { content.watches.append(watch) }
    func removeWatch(_ id: UUID) { content.watches.removeAll { $0.id == id } }

    func update(_ watch: SavedWatch) {
        guard let index = content.watches.firstIndex(where: { $0.id == watch.id }) else { return }
        content.watches[index] = watch
    }

    func queueBooks(_ paths: [String]) {
        content.pendingBooks += paths.filter { !content.pendingBooks.contains($0) }
    }

    func removeBook(_ path: String) { content.pendingBooks.removeAll { $0 == path } }
}
