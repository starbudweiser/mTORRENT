import AppKit
import Foundation
import Observation
import SwiftUI
import TorkCore
import UniformTypeIdentifiers

public enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
    case dark = "Sombre"
    case light = "Sable"
    case system = "Auto"

    public var id: String { rawValue }

    var nsAppearance: NSAppearance? {
        switch self {
        case .dark: return NSAppearance(named: .darkAqua)
        case .light: return NSAppearance(named: .aqua)
        case .system: return nil
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

public enum SortColumn: String, Sendable {
    case score
    case title
    case seeders
    case leechers
    case size
    case sources
}

public enum QuickFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "Tous"
    case uhd = "2160p"
    case fhd = "1080p"
    case hevc = "HEVC"
    case epub = "EPUB"
    case pdf = "PDF"
    case comics = "BD (CBZ/CBR)"
    case audiobook = "Audio (MP3/M4B)"
    case trusted = "Vérifiés"

    public var id: String { rawValue }

    public static func filters(for scope: SearchScope) -> [QuickFilter] {
        switch scope {
        case .all, .movies, .series, .documentaries, .tvShows:
            return [.all, .uhd, .fhd, .hevc, .trusted]
        case .pcGames, .macGames, .android:
            return [.all, .trusted]
        case .books:
            return [.all, .epub, .pdf, .comics, .audiobook, .trusted]
        }
    }

    public func matches(_ result: TorrentResult) -> Bool {
        switch self {
        case .all:
            return true
        case .uhd:
            return result.tags.contains("2160p")
        case .fhd:
            return result.tags.contains("1080p")
        case .hevc:
            return result.tags.contains("HEVC")
        case .epub:
            return result.tags.contains("EPUB")
        case .pdf:
            return result.tags.contains("PDF")
        case .comics:
            return result.tags.contains("CBZ") || result.tags.contains("CBR") || result.category == "602"
        case .audiobook:
            return result.tags.contains("MP3")
                || result.tags.contains("M4B")
                || result.tags.contains("FLAC")
                || result.tags.contains("Audio")
                || result.category == "102"
        case .trusted:
            return result.trusted
        }
    }
}

@MainActor
@Observable
final class SearchViewModel {
    var query: String = ""
    var results: [TorrentResult] = []
    var selectedID: TorrentResult.ID?
    var isSearching: Bool = false
    var durationMs: Int = 0
    var providerErrors: [String: String] = [:]

    var searchScope: SearchScope = .all
    var selectedLanguages: Set<LanguageFilter> = []
    var quickFilter: QuickFilter = .all
    var sortColumn: SortColumn = .score
    var sortAscending: Bool = false
    var appearance: AppAppearance = AppAppearance(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "") ?? .dark {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: "appearance") }
    }
    var autoConvertMkv: Bool = UserDefaults.standard.bool(forKey: "auto.mkv") {
        didSet { UserDefaults.standard.set(autoConvertMkv, forKey: "auto.mkv") }
    }
    var autoSendBooks: Bool = UserDefaults.standard.bool(forKey: "auto.books") {
        didSet {
            UserDefaults.standard.set(autoSendBooks, forKey: "auto.books")
            sendPendingBooks()
        }
    }
    var textScale: Double = Fonts.savedScale {
        didSet {
            Fonts.scale = textScale
            UserDefaults.standard.set(textScale, forKey: Fonts.scaleKey)
        }
    }
    let library = Library()
    var isSendingBooks = false
    var isCheckingWatches = false
    var showWatchesSheet = false
    var filesTorrent: TransmissionTorrent?
    var subtitlesTorrent: TransmissionTorrent?
    @ObservationIgnored var automationStarted = false
    var appLanguage: AppLanguage = AppLanguage.systemDefault {
        didSet { CoreL10n.language = appLanguage.rawValue }
    }
    var showDownloadsDrawer: Bool = false

    var showCatalogPanel: Bool = false
    var selectedPortal: PortalSource = .knaben
    var selectedCatalogScope: SearchScope = .movies
    var catalogResults: [TorrentResult] = []
    var isLoadingCatalog: Bool = false
    var isLoadingMoreCatalog: Bool = false
    var canLoadMoreCatalog: Bool = true
    var catalogPage: Int = 1
    var catalogError: String?
    var catalogDurationMs: Int = 0

    var showTrailerPlayer: Bool = false
    var isLoadingTrailer: Bool = false
    var trailerTitle: String = ""
    var trailerStreamURL: URL?
    var trailerStreamHeaders: [String: String] = [:]
    var trailerEmbedHTML: String?
    var trailerBaseURL: URL?
    var trailerEmbedURL: URL?
    var trailerWatchURL: URL?

    struct MkvQueueItem: Identifiable {
        enum Status: Equatable {
            case queued
            case converting
            case completed
            case failed(String)
        }

        let id = UUID()
        let inputURL: URL
        var outputURL: URL?
        var status: Status = .queued
        var keepSource = false
        var progress: Double = 0
    }

    var showMkvConverterSheet: Bool = false
    var mkvQueue: [MkvQueueItem] = []
    var mkvMode: MkvConversionMode = .fast
    var mkvSubtitleMode: MkvSubtitleMode = .convertText
    var mkvOutputFolder: URL?
    var mkvDeleteSourceAfterConversion: Bool = false
    var isConvertingMkvQueue: Bool = false

    var showConverterSheet: Bool = false
    var converterInputURL: URL?
    var converterTitle: String = ""
    var converterAuthor: String = ""
    var converterLanguage: String = AppLanguage.systemDefault.rawValue
    var converterMode: EpubConversionMode = .auto
    var converterGrayscale: Bool = false
    var converterConvertToKepub: Bool = true
    var converterEjectAfter: Bool = false
    var isConverting: Bool = false
    var conversionProgress: Double = 0
    var conversionStatus: String = ""
    var conversionResult: EpubConversionResult?
    var conversionError: String?

    var readyEPUBURL: URL? {
        if let out = conversionResult?.outputURL {
            return out
        }
        if let input = converterInputURL, input.pathExtension.lowercased() == "epub" {
            return input
        }
        return nil
    }

    var doctorChecks: [DoctorCheck] = []
    var isRunningDoctor: Bool = false
    var showDoctorSheet: Bool = false

    var toastMessage: String?

    let transmission = TransmissionEngine()
    let ereader = EReaderMonitor()
    private let aggregator = Aggregator()
    private var searchTask: Task<Void, Never>?
    private var catalogTask: Task<Void, Never>?
    private var trailerTask: Task<Void, Never>?
    private var mkvQueueTask: Task<Void, Never>?
    private var doctorTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    var legibleFont: Bool = UserDefaults.standard.bool(forKey: Fonts.defaultsKey) {
        didSet {
            Fonts.apply(legibleFont)
            UserDefaults.standard.set(legibleFont, forKey: Fonts.defaultsKey)
        }
    }

    init() {
        Fonts.apply(UserDefaults.standard.bool(forKey: Fonts.defaultsKey))
        Fonts.scale = Fonts.savedScale
        CoreL10n.language = appLanguage.rawValue
    }

    var filteredCatalogResults: [TorrentResult] {
        let applyQuickFilter = QuickFilter.filters(for: selectedCatalogScope).contains(quickFilter)
        return catalogResults.filter { item in
            Ranker.matchesLanguages(item, selected: selectedLanguages)
                && (!applyQuickFilter || quickFilter.matches(item))
        }
    }

    var availableFilters: [QuickFilter] {
        QuickFilter.filters(for: searchScope)
    }

    var filteredResults: [TorrentResult] {
        let filtered = results.filter {
            quickFilter.matches($0) && Ranker.matchesLanguages($0, selected: selectedLanguages)
        }

        let asc = sortAscending
        switch sortColumn {
        case .score:
            return filtered.sorted { asc ? $0.score < $1.score : $0.score > $1.score }
        case .title:
            return filtered.sorted {
                let cmp = $0.title.localizedCaseInsensitiveCompare($1.title)
                return asc ? cmp == .orderedAscending : cmp == .orderedDescending
            }
        case .seeders:
            return filtered.sorted { asc ? $0.seeders < $1.seeders : $0.seeders > $1.seeders }
        case .leechers:
            return filtered.sorted { asc ? $0.leechers < $1.leechers : $0.leechers > $1.leechers }
        case .size:
            return filtered.sorted { asc ? $0.sizeBytes < $1.sizeBytes : $0.sizeBytes > $1.sizeBytes }
        case .sources:
            return filtered.sorted {
                let lhs = $0.sources.joined(separator: ", ")
                let rhs = $1.sources.joined(separator: ", ")
                let cmp = lhs.localizedCaseInsensitiveCompare(rhs)
                return asc ? cmp == .orderedAscending : cmp == .orderedDescending
            }
        }
    }

    func toggleSort(_ column: SortColumn) {
        if sortColumn == column {
            sortAscending.toggle()
        } else {
            sortColumn = column
            sortAscending = (column == .title || column == .sources)
        }
    }

    var selectedResult: TorrentResult? {
        guard let selectedID else { return nil }
        return filteredResults.first { $0.id == selectedID } ?? results.first { $0.id == selectedID }
    }

    func toggleLanguage(_ language: LanguageFilter) {
        let hadFrench = selectedLanguages.contains(.french)
        if selectedLanguages.contains(language) {
            selectedLanguages.remove(language)
        } else {
            selectedLanguages.insert(language)
        }
        let hasFrench = selectedLanguages.contains(.french)
        if !hadFrench && hasFrench && !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            search()
        }
    }

    func selectScope(_ scope: SearchScope) {
        guard scope != searchScope else { return }
        searchScope = scope
        if !availableFilters.contains(quickFilter) {
            quickFilter = .all
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            searchTask?.cancel()
            isSearching = false
            results = []
            providerErrors = [:]
            selectedID = nil
        } else {
            search()
        }
    }

    func applyFormatHint(_ format: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let tokens = trimmed.lowercased().split(separator: " ").map(String.init)
        if !tokens.contains(format.lowercased()) {
            query = trimmed.isEmpty ? format : "\(trimmed) \(format)"
        }
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            search()
        }
    }

    func search() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        library.recordSearch(trimmed)

        searchTask?.cancel()
        isSearching = true
        providerErrors = [:]
        let activeScope = searchScope
        let activeLanguages = selectedLanguages

        searchTask = Task {
            let report = await aggregator.search(query: trimmed, scope: activeScope, languages: activeLanguages)
            guard !Task.isCancelled else { return }
            self.results = report.results
            self.durationMs = report.durationMs
            self.providerErrors = report.providerErrors
            self.selectedID = report.results.first?.id
            self.isSearching = false
        }
    }

    func runDoctor() {
        doctorTask?.cancel()
        showDoctorSheet = true
        isRunningDoctor = true
        doctorChecks = []

        doctorTask = Task {
            let checks = await aggregator.doctor()
            guard !Task.isCancelled else { return }
            self.doctorChecks = checks
            self.isRunningDoctor = false
        }
    }

    func copyToPasteboard(_ text: String, label: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        showToast(L10n.f("toast.copied", appLanguage, label))
    }

    func downloadResult(_ result: TorrentResult) {
        if !fitsOnDisk(result), !confirm(
            title: L10n.t("disk.title"),
            message: L10n.f("disk.message", appLanguage, Magnet.formatBytes(result.sizeBytes), Magnet.formatBytes(transmission.freeSpace ?? 0)),
            action: L10n.t("disk.anyway")
        ) {
            return
        }
        showDownloadsDrawer = true
        transmission.showDownloadsSheet = true
        Task {
            _ = await transmission.ensureRunning()
            let ok = await transmission.addMagnet(result.magnet)
            if ok {
                library.recordDownload(result)
                showToast(L10n.t("toast.downloadStarted"))
            } else {
                showToast(transmission.lastError ?? L10n.t("toast.downloadFailed"))
            }
        }
    }

    func toggleCatalogPanel() {
        showCatalogPanel.toggle()
        if showCatalogPanel && catalogResults.isEmpty && !isLoadingCatalog {
            loadCatalog()
        }
    }

    func selectPortal(_ portal: PortalSource) {
        selectedPortal = portal
        if !portal.supportedScopes.contains(selectedCatalogScope) {
            selectedCatalogScope = portal.supportedScopes.first ?? .all
        }
        loadCatalog()
    }

    func selectCatalogScope(_ scope: SearchScope) {
        selectedCatalogScope = scope
        loadCatalog()
    }

    func loadCatalog() {
        catalogTask?.cancel()
        isLoadingCatalog = true
        isLoadingMoreCatalog = false
        canLoadMoreCatalog = true
        catalogPage = 1
        catalogError = nil
        let portal = selectedPortal
        let scope = selectedCatalogScope

        catalogTask = Task {
            let report = await aggregator.browse(portal: portal, scope: scope, page: 1)
            guard !Task.isCancelled else { return }
            self.catalogResults = report.results
            self.catalogDurationMs = report.durationMs
            self.catalogError = report.providerErrors[portal.rawValue]
            self.canLoadMoreCatalog = !report.results.isEmpty
            self.isLoadingCatalog = false
        }
    }

    func loadMoreCatalog() {
        guard !isLoadingCatalog, !isLoadingMoreCatalog, canLoadMoreCatalog else { return }
        isLoadingMoreCatalog = true
        let nextPage = catalogPage + 1
        let portal = selectedPortal
        let scope = selectedCatalogScope

        catalogTask = Task {
            let report = await aggregator.browse(portal: portal, scope: scope, page: nextPage)
            guard !Task.isCancelled else { return }
            let existingIDs = Set(self.catalogResults.map(\.id))
            let fresh = report.results.filter { !existingIDs.contains($0.id) }
            if fresh.isEmpty {
                self.canLoadMoreCatalog = false
            } else {
                self.catalogResults.append(contentsOf: fresh)
                self.catalogPage = nextPage
            }
            self.catalogDurationMs = report.durationMs
            self.isLoadingMoreCatalog = false
        }
    }

    func inspectCatalogResult(_ item: TorrentResult) {
        if !results.contains(where: { $0.id == item.id }) {
            results.insert(item, at: 0)
        }
        selectedID = item.id
    }

    func watchTrailer(for item: TorrentResult) {
        trailerTask?.cancel()
        trailerTitle = TrailerService.cleanMovieTitle(from: item.title)
        if trailerTitle.isEmpty { trailerTitle = item.title }
        trailerStreamURL = nil
        trailerStreamHeaders = [:]
        trailerEmbedHTML = nil
        trailerBaseURL = nil
        trailerEmbedURL = nil
        trailerWatchURL = nil
        isLoadingTrailer = true
        showTrailerPlayer = true

        trailerTask = Task { [weak self] in
            guard let self else { return }
            do {
                let res = try await TrailerService.findTrailer(for: item.title)
                guard !Task.isCancelled else { return }
                self.trailerTitle = res.cleanTitle
                self.trailerStreamURL = res.streamURL
                self.trailerStreamHeaders = res.streamHeaders
                self.trailerEmbedHTML = res.embedHTML
                self.trailerBaseURL = res.baseURL
                self.trailerEmbedURL = res.embedURL
                self.trailerWatchURL = res.watchURL
                self.isLoadingTrailer = false
            } catch {
                guard !Task.isCancelled else { return }
                self.isLoadingTrailer = false
                self.showToast(L10n.t("toast.noTrailer"))
            }
        }
    }

    func closeTrailerPlayer() {
        trailerTask?.cancel()
        showTrailerPlayer = false
        trailerStreamURL = nil
        trailerStreamHeaders = [:]
        trailerEmbedHTML = nil
        trailerBaseURL = nil
        trailerEmbedURL = nil
        trailerWatchURL = nil
        isLoadingTrailer = false
    }

    func toggleDownloadsDrawer() {
        showDownloadsDrawer.toggle()
        transmission.showDownloadsSheet = showDownloadsDrawer
        if showDownloadsDrawer {
            Task {
                _ = await transmission.ensureRunning()
                await transmission.refresh()
                transmission.startPollingIfNeeded()
                await transmission.checkForEngineUpdate()
            }
        }
    }

    /// Un traitement en cours interdit l'installation d'une mise à jour.
    var hasActiveWork: Bool {
        isConvertingMkvQueue || isConverting || isSendingBooks || ereader.isSending || transmission.isUpdatingEngine
            || transmission.torrents.contains { [.check, .checkWait, .download, .downloadWait].contains($0.status) }
    }

    func cycleAppearance() {
        switch appearance {
        case .dark: appearance = .light
        case .light: appearance = .system
        case .system: appearance = .dark
        }
    }

    func setAppLanguage(_ lang: AppLanguage) {
        appLanguage = lang
        UserDefaults.standard.set(lang.rawValue, forKey: "tork.appLanguage")
    }

    // MARK: - MKV → MP4 Queue

    func openMkvConverter(initialFiles: [URL] = []) {
        if !initialFiles.isEmpty {
            addMkvFiles(initialFiles)
        }
        showMkvConverterSheet = true
    }

    func pickMkvFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.init(filenameExtension: "mkv")!]
        panel.prompt = L10n.t("panel.addToQueue")
        if panel.runModal() == .OK {
            addMkvFiles(panel.urls)
        }
    }

    func pickMkvOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = L10n.t("panel.chooseFolder")
        if panel.runModal() == .OK, let url = panel.url {
            mkvOutputFolder = url
        }
    }

    func addMkvFiles(_ urls: [URL], keepSource: Bool = false) {
        var existingPaths = Set(mkvQueue.map { $0.inputURL.path })
        var added = 0
        let fm = FileManager.default

        func appendIfMkv(_ fileURL: URL) {
            guard fileURL.pathExtension.lowercased() == "mkv",
                  existingPaths.insert(fileURL.path).inserted else { return }
            mkvQueue.append(MkvQueueItem(inputURL: fileURL, keepSource: keepSource))
            added += 1
        }

        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                if let enumerator = fm.enumerator(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) {
                    for case let fileURL as URL in enumerator {
                        appendIfMkv(fileURL)
                    }
                }
            } else {
                appendIfMkv(url)
            }
        }
        if added > 0 {
            showToast(L10n.f(added > 1 ? "toast.mkvAdded.many" : "toast.mkvAdded.one", appLanguage, added))
        }
    }

    func removeMkvItem(_ id: UUID) {
        mkvQueue.removeAll { $0.id == id && $0.status != .converting }
    }

    func clearCompletedMkvItems() {
        mkvQueue.removeAll {
            if case .completed = $0.status { return true }
            return false
        }
    }

    func clearAllMkvItems() {
        guard !isConvertingMkvQueue else { return }
        mkvQueue.removeAll()
    }

    func startMkvQueue() {
        guard !isConvertingMkvQueue else { return }
        let hasPending = mkvQueue.contains {
            if case .queued = $0.status { return true }
            if case .failed = $0.status { return true }
            return false
        }
        guard hasPending else { return }

        for idx in mkvQueue.indices {
            if case .failed = mkvQueue[idx].status {
                mkvQueue[idx].status = .queued
                mkvQueue[idx].progress = 0
            }
        }

        isConvertingMkvQueue = true
        let mode = mkvMode
        let subtitleMode = mkvSubtitleMode
        let outputFolder = mkvOutputFolder
        let deleteSource = mkvDeleteSourceAfterConversion

        mkvQueueTask = Task { [weak self] in
            guard let self else { return }
            var completedCount = 0
            while !Task.isCancelled {
                guard let nextIndex = self.mkvQueue.firstIndex(where: { $0.status == .queued }) else {
                    break
                }
                let itemID = self.mkvQueue[nextIndex].id
                let inputURL = self.mkvQueue[nextIndex].inputURL
                let keepSource = self.mkvQueue[nextIndex].keepSource
                self.mkvQueue[nextIndex].status = .converting
                self.mkvQueue[nextIndex].progress = 0

                do {
                    let outURL = try await MkvConverter.convert(
                        inputURL: inputURL,
                        outputDirectory: outputFolder,
                        mode: mode,
                        subtitleMode: subtitleMode
                    ) { [weak self] progress in
                        Task { @MainActor [weak self] in
                            guard let self,
                                  let idx = self.mkvQueue.firstIndex(where: { $0.id == itemID }) else { return }
                            self.mkvQueue[idx].progress = progress
                        }
                    }
                    if let idx = self.mkvQueue.firstIndex(where: { $0.id == itemID }) {
                        self.mkvQueue[idx].outputURL = outURL
                        self.mkvQueue[idx].progress = 1.0
                        self.mkvQueue[idx].status = .completed
                        completedCount += 1
                    }
                    if deleteSource, !keepSource,
                       let attrs = try? FileManager.default.attributesOfItem(atPath: outURL.path),
                       let size = attrs[.size] as? NSNumber,
                       size.int64Value > 0 {
                        do {
                            try FileManager.default.trashItem(at: inputURL, resultingItemURL: nil)
                        } catch {
                            try? FileManager.default.removeItem(at: inputURL)
                        }
                    }
                } catch {
                    if let idx = self.mkvQueue.firstIndex(where: { $0.id == itemID }) {
                        if Task.isCancelled {
                            self.mkvQueue[idx].status = .queued
                            self.mkvQueue[idx].progress = 0
                        } else {
                            self.mkvQueue[idx].status = .failed(error.localizedDescription)
                        }
                    }
                }
            }
            self.isConvertingMkvQueue = false
            if completedCount > 0 {
                self.showToast(L10n.f(completedCount > 1 ? "toast.mkvDone.many" : "toast.mkvDone.one", self.appLanguage, completedCount))
            }
        }
    }

    func cancelMkvQueue() {
        mkvQueueTask?.cancel()
        mkvQueueTask = nil
        isConvertingMkvQueue = false
    }

    func openConverter(with url: URL? = nil) {
        if let url {
            converterInputURL = url
            converterTitle = url.deletingPathExtension().lastPathComponent
        }
        conversionResult = nil
        conversionError = nil
        conversionProgress = 0
        conversionStatus = ""
        showConverterSheet = true
    }

    func pickFileToConvert() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.t("panel.select")
        if panel.runModal() == .OK, let url = panel.url {
            converterInputURL = url
            converterTitle = url.deletingPathExtension().lastPathComponent
            conversionResult = nil
            conversionError = nil
        }
    }

    func runConversion() {
        guard let inputURL = converterInputURL, !isConverting else { return }
        isConverting = true
        conversionError = nil
        conversionResult = nil
        conversionProgress = 0.05
        conversionStatus = L10n.t("epub.preparing")

        let options = EpubConversionOptions(
            title: converterTitle,
            author: converterAuthor.isEmpty ? L10n.t("epub.unknownAuthor", AppLanguage(rawValue: converterLanguage) ?? appLanguage) : converterAuthor,
            language: converterLanguage,
            mode: converterMode,
            grayscaleEInk: converterGrayscale
        )

        Task { [weak self] in
            guard let self else { return }
            do {
                let result: EpubConversionResult
                if inputURL.pathExtension.lowercased() == "epub" {
                    self.conversionProgress = 0.4
                    self.conversionStatus = L10n.t("epub.toKepub")
                    let kepubURL = try await EpubConverter.convertToKepub(inputEPUB: inputURL)
                    let size = (try? FileManager.default.attributesOfItem(atPath: kepubURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                    result = EpubConversionResult(
                        outputURL: kepubURL,
                        pageOrChapterCount: 1,
                        outputSizeBytes: size,
                        resolvedMode: .bookReflowable
                    )
                } else {
                    var epubResult = try await EpubConverter.convert(
                        inputURL: inputURL,
                        options: options,
                        onProgress: { [weak self] progress, status in
                            Task { @MainActor in
                                self?.conversionProgress = progress
                                self?.conversionStatus = status
                            }
                        }
                    )
                    if self.converterConvertToKepub && EpubConverter.isKepubifyAvailable {
                        self.conversionProgress = 0.96
                        self.conversionStatus = L10n.t("epub.kepubForKobo")
                        var kepubURLs: [URL] = []
                        var totalKepubSize: Int64 = 0
                        for (i, epubURL) in epubResult.batchOutputURLs.enumerated() {
                            if epubResult.batchOutputURLs.count > 1 {
                                self.conversionStatus = "KEPUB [\(i + 1)/\(epubResult.batchOutputURLs.count)] \(epubURL.lastPathComponent)"
                            }
                            let kepubURL = try await EpubConverter.convertToKepub(inputEPUB: epubURL)
                            try? FileManager.default.removeItem(at: epubURL)
                            kepubURLs.append(kepubURL)
                            totalKepubSize += (try? FileManager.default.attributesOfItem(atPath: kepubURL.path)[.size] as? NSNumber)?.int64Value ?? 0
                        }
                        let mainOut = kepubURLs.count == 1 ? kepubURLs[0] : epubResult.outputURL
                        epubResult = EpubConversionResult(
                            outputURL: mainOut,
                            pageOrChapterCount: epubResult.pageOrChapterCount,
                            outputSizeBytes: totalKepubSize,
                            resolvedMode: epubResult.resolvedMode,
                            batchOutputURLs: kepubURLs
                        )
                    }
                    result = epubResult
                }
                self.conversionResult = result
                self.isConverting = false
                self.showToast(L10n.f("toast.fileReady", self.appLanguage, result.outputURL.lastPathComponent))
            } catch {
                self.conversionError = error.localizedDescription
                self.isConverting = false
            }
        }
    }

    func sendConvertedToEReader() {
        let urls: [URL]
        if let batch = conversionResult?.batchOutputURLs, !batch.isEmpty {
            urls = batch
        } else if let single = readyEPUBURL {
            urls = [single]
        } else {
            return
        }

        let defaultTitle = converterTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let author = converterAuthor.trimmingCharacters(in: .whitespacesAndNewlines)
        let useKepub = converterConvertToKepub
        let eject = converterEjectAfter

        Task { [weak self] in
            guard let self else { return }
            var sentCount = 0
            for (idx, fileURL) in urls.enumerated() {
                let itemTitle = urls.count == 1 && !defaultTitle.isEmpty
                    ? defaultTitle
                    : fileURL.deletingPathExtension().lastPathComponent.replacingOccurrences(of: ".kepub", with: "")
                let shouldEject = eject && (idx == urls.count - 1)
                if await self.ereader.send(
                    epubURL: fileURL,
                    title: itemTitle,
                    author: author,
                    convertToKepub: useKepub,
                    ejectAfter: shouldEject
                ) != nil {
                    sentCount += 1
                } else {
                    break
                }
            }

            if sentCount > 0 {
                let targetName = self.ereader.activeDestinationName ?? L10n.t("epub.reader")
                self.showToast(sentCount == 1 ? L10n.f("toast.sent", self.appLanguage, targetName) : L10n.f("toast.sentMany", self.appLanguage, sentCount, targetName))
            } else if let err = self.ereader.sendError {
                self.showToast(err)
            }
        }
    }

    func revealConvertedFile() {
        guard let url = conversionResult?.outputURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func handleIncomingURL(_ url: URL) {
        let scheme = url.scheme?.lowercased()
        if scheme == "magnet" {
            showDownloadsDrawer = true
            transmission.showDownloadsSheet = true
            Task {
                let ok = await transmission.addMagnet(url.absoluteString)
                showToast(ok ? L10n.t("toast.magnetAdded") : (transmission.lastError ?? L10n.t("toast.magnetFailed")))
            }
        } else if url.isFileURL, url.pathExtension.lowercased() == "torrent" {
            showDownloadsDrawer = true
            transmission.showDownloadsSheet = true
            Task {
                let ok = await transmission.addTorrentFile(at: url)
                showToast(ok ? L10n.t("toast.torrentAdded") : (transmission.lastError ?? L10n.t("toast.torrentFailed")))
            }
        }
    }

    func openMagnet(_ magnet: String) {
        guard let url = URL(string: magnet) else {
            showToast(L10n.t("toast.badMagnet"))
            return
        }
        let externalApps = NSWorkspace.shared.urlsForApplications(toOpen: url)
            .filter { $0.standardizedFileURL != Bundle.main.bundleURL.standardizedFileURL }
        if let targetApp = externalApps.first {
            let config = NSWorkspace.OpenConfiguration()
            NSWorkspace.shared.open([url], withApplicationAt: targetApp, configuration: config) { [weak self] _, error in
                Task { @MainActor in
                    if error != nil {
                        self?.copyToPasteboard(magnet, label: "Magnet")
                    } else {
                        self?.showToast(L10n.f("toast.openedIn", .systemDefault, targetApp.deletingPathExtension().lastPathComponent))
                    }
                }
            }
        } else {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(magnet, forType: .string)
            showToast(L10n.t("toast.noClient"))
        }
    }

    /// Alerte à deux boutons ; vrai si l'action est confirmée.
    func confirm(title: String, message: String, action: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L10n.t("action.cancel", appLanguage))
        alert.addButton(withTitle: action)
        return alert.runModal() == .alertSecondButtonReturn
    }

    func deleteWithFiles(_ torrent: TransmissionTorrent) {
        guard confirm(title: L10n.t("delete.title", appLanguage),
                      message: L10n.f("delete.message", appLanguage, torrent.name),
                      action: L10n.t("delete.confirm", appLanguage)) else { return }
        transmission.removeAndTrash(torrent)
    }

    func notice(_ message: String) { showToast(message) }

    private func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            if self.toastMessage == message {
                self.toastMessage = nil
            }
        }
    }
}
