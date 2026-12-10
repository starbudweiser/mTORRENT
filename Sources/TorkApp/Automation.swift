import AppKit
import TorkCore

/// Ce qui se passe sans clic : fin de téléchargement, envoi à la liseuse, recherches suivies.
extension SearchViewModel {
    static let bookExtensions: Set<String> = ["epub", "cbz", "cbr"]

    func startAutomation() {
        guard !automationStarted else { return }
        automationStarted = true
        Notifier.shared.start()
        transmission.onCompleted = { [weak self] torrent in self?.downloadCompleted(torrent) }
        ereader.onDeviceChange = { [weak self] in self?.sendPendingBooks() }
        sendPendingBooks()
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            while !Task.isCancelled {
                await self?.checkWatches()
                try? await Task.sleep(for: .seconds(2 * 3600))
            }
        }
    }

    private static func files(at url: URL, extensions: Set<String>) -> [URL] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else { return [] }
        guard isDirectory.boolValue else { return extensions.contains(url.pathExtension.lowercased()) ? [url] : [] }
        let all = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        return (all?.allObjects as? [URL] ?? []).filter { extensions.contains($0.pathExtension.lowercased()) }
    }

    private func downloadCompleted(_ torrent: TransmissionTorrent) {
        let target = URL(fileURLWithPath: torrent.downloadDir).appendingPathComponent(torrent.name)
        Notifier.shared.post(title: L10n.t("notify.done"), body: torrent.name, path: target.path)
        if autoConvertMkv {
            // Les sources restent en place : Transmission continue de les partager.
            let videos = Self.files(at: target, extensions: ["mkv"])
            if !videos.isEmpty {
                addMkvFiles(videos, keepSource: true)
                startMkvQueue()
            }
        }
        if autoSendBooks {
            library.queueBooks(Self.files(at: target, extensions: Self.bookExtensions).map(\.path))
            sendPendingBooks()
        }
    }

    private var readerReachable: Bool {
        if ereader.device != nil { return true }
        guard let folder = ereader.customDestination else { return false }
        return FileManager.default.fileExists(atPath: folder.path)
    }

    /// Les livres attendent ici tant que la liseuse n'est pas branchée.
    func sendPendingBooks() {
        guard autoSendBooks, !isSendingBooks, !library.pendingBooks.isEmpty, readerReachable else { return }
        isSendingBooks = true
        Task {
            defer { isSendingBooks = false }
            for path in library.pendingBooks {
                let source = URL(fileURLWithPath: path)
                guard FileManager.default.fileExists(atPath: path) else {
                    library.removeBook(path)
                    continue
                }
                let work = FileManager.default.temporaryDirectory.appendingPathComponent("mtorrent-auto-\(UUID().uuidString)", isDirectory: true)
                defer { try? FileManager.default.removeItem(at: work) }
                var epub = source
                let title = source.deletingPathExtension().lastPathComponent
                if source.pathExtension.lowercased() != "epub" {
                    do {
                        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
                        epub = try await EpubConverter.convert(
                            inputURL: source,
                            outputURL: work.appendingPathComponent("\(title).epub"),
                            options: EpubConversionOptions(title: title, language: appLanguage.rawValue)
                        ).outputURL
                    } catch {
                        library.removeBook(path)
                        notice(error.localizedDescription)
                        continue
                    }
                }
                guard readerReachable,
                      await ereader.send(epubURL: epub, title: title, author: "", convertToKepub: true, ejectAfter: false) != nil
                else { break }
                library.removeBook(path)
                Notifier.shared.post(title: L10n.f("toast.sent", appLanguage, ereader.activeDestinationName ?? L10n.t("epub.reader")), body: title)
            }
        }
    }

    // MARK: - Recherches suivies

    private func results(for watch: SavedWatch) async -> [TorrentResult] {
        let languages = Set(watch.languages.compactMap(LanguageFilter.init(rawValue:)))
        let report = await Aggregator().search(query: watch.query, scope: watch.searchScope, languages: languages)
        let quality = QuickFilter(rawValue: watch.quality) ?? .all
        return report.results.filter { quality.matches($0) && Ranker.matchesLanguages($0, selected: languages) }
    }

    func followCurrentSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !library.watches.contains(where: { $0.query.caseInsensitiveCompare(trimmed) == .orderedSame && $0.searchScope == searchScope })
        else { return }
        let watch = SavedWatch(query: trimmed, scope: searchScope, languages: selectedLanguages.map(\.rawValue), quality: quickFilter.rawValue)
        library.add(watch)
        Task { await check(watch) }
    }

    func checkWatches() async {
        guard !isCheckingWatches else { return }
        isCheckingWatches = true
        defer { isCheckingWatches = false }
        for watch in library.watches {
            await check(watch)
        }
    }

    private func check(_ watch: SavedWatch) async {
        let found = await results(for: watch)
        // La recherche a pu être modifiée ou retirée pendant l'attente.
        guard !found.isEmpty, var current = library.watches.first(where: { $0.id == watch.id }) else { return }
        let fresh = WatchMatcher.newItems(found, watch: current)
        if !current.primed {
            current.primed = true
            current.seen += fresh.map(\.key)
        } else if current.autoDownload {
            // Trois au plus par passage ; le reste suivra au passage suivant.
            for item in fresh.prefix(3) {
                guard fitsOnDisk(item.result), await transmission.addMagnet(item.result.magnet) else { break }
                library.recordDownload(item.result)
                current.seen.append(item.key)
                Notifier.shared.post(title: L10n.t("notify.watchStarted"), body: item.result.title)
            }
        } else if let first = fresh.first {
            current.seen += fresh.map(\.key)
            let body = fresh.count == 1 ? first.result.title : "\(current.query) (\(fresh.count))"
            Notifier.shared.post(title: L10n.t("notify.watchNew"), body: body)
        }
        library.update(current)
    }

    func fitsOnDisk(_ result: TorrentResult) -> Bool {
        guard let free = transmission.freeSpace else { return true }
        return result.sizeBytes <= free
    }
}
