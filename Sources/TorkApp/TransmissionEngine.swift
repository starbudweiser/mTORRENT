import AppKit
import Foundation
import Observation
import TorkCore

struct SavedDownloadEntry: Codable, Sendable, Equatable {
    let id: String
    let magnet: String?
    let torrentBackupPath: String?
    let downloadDir: String
    let addedAt: Date
}

@MainActor
@Observable
final class TransmissionEngine {
    var torrents: [TransmissionTorrent] = []
    var isRunning: Bool = false
    var isStarting: Bool = false
    var isUpdatingEngine: Bool = false
    var engineVersion: String = ""
    var availableEngineUpdate: String?
    var lastError: String?
    var showDownloadsSheet: Bool = false

    var downloadDirectory: String {
        didSet {
            UserDefaults.standard.set(downloadDirectory, forKey: "transmission.downloadDir")
        }
    }

    var activeCount: Int {
        torrents.filter { $0.status.isActive }.count
    }

    var totalDownloadRate: Int64 {
        torrents.reduce(0) { $0 + $1.rateDownload }
    }

    private let port: Int = AppEnvironment.rpcPort
    private let rpc: TransmissionRPCClient
    private var daemonProcess: Process?
    private var terminationObserver: NSObjectProtocol?
    private var pollTask: Task<Void, Never>?

    init() {
        let savedDir = UserDefaults.standard.string(forKey: "transmission.downloadDir")
        let defaultDownloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
            ?? (NSHomeDirectory() + "/Downloads")
        self.downloadDirectory = savedDir
            ?? (AppEnvironment.isDev ? defaultDownloads + "/" + AppEnvironment.name : defaultDownloads)
        self.rpc = TransmissionRPCClient(port: AppEnvironment.rpcPort)

        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stopDaemon(waitForExit: true)
            }
        }

        Task {
            await self.restorePersistedDownloads()
        }
    }

    func ensureRunning() async -> Bool {
        if await rpc.ping() {
            // If a previously running daemon was bound to 127.0.0.1 for P2P, restart it cleanly.
            if Self.hasLoopbackPeerBind() {
                stopDaemon(waitForExit: true)
                daemonProcess = nil
            } else {
                isRunning = true
                return true
            }
        }
        guard !isStarting else { return false }
        isStarting = true
        lastError = nil
        defer { isStarting = false }

        guard let binaryInfo = Self.locateDaemonBinary() else {
            lastError = "Moteur Transmission introuvable"
            return false
        }
        if !binaryInfo.version.isEmpty {
            engineVersion = binaryInfo.version
        }
        let binaryURL = binaryInfo.url

        let configDir = Self.transmissionConfigDirectory()
        try? FileManager.default.createDirectory(at: configDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(atPath: downloadDirectory, withIntermediateDirectories: true)
        Self.patchSettingsJSON(in: configDir, defaultTrackers: Magnet.defaultTrackers.joined(separator: "\n"))

        let process = Process()
        process.executableURL = binaryURL
        process.arguments = [
            "--foreground",
            "--port", "\(port)",
            "--bind-address-ipv4", "0.0.0.0",
            "--no-auth",
            "--dht",
            "--portmap",
            "--peerlimit-global", "400",
            "--peerlimit-torrent", "80",
            "--encryption-preferred",
            "--config-dir", configDir.path,
            "--download-dir", downloadDirectory,
            "--no-incomplete-dir"
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            daemonProcess = process
        } catch {
            lastError = error.localizedDescription
            return false
        }

        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(150))
            if await rpc.ping() {
                isRunning = true
                return true
            }
        }

        lastError = "Le moteur Transmission n'a pas répondu"
        return false
    }

    func addMagnet(_ magnet: String) async -> Bool {
        guard await ensureRunning() else { return false }
        do {
            _ = try await rpc.addTorrent(magnet: magnet, downloadDir: downloadDirectory)
            let key = Magnet.extractInfoHash(from: magnet) ?? magnet
            upsertSavedDownload(
                SavedDownloadEntry(
                    id: key.lowercased(),
                    magnet: magnet,
                    torrentBackupPath: nil,
                    downloadDir: downloadDirectory,
                    addedAt: Date()
                )
            )
            await refresh()
            startPollingIfNeeded()
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func addTorrentFile(at url: URL) async -> Bool {
        guard await ensureRunning() else { return false }
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                url.stopAccessingSecurityScopedResource()
            }
        }
        do {
            let data = try Data(contentsOf: url)
            let backupURL = Self.torrentsBackupDirectory().appendingPathComponent("\(UUID().uuidString).torrent")
            try? FileManager.default.createDirectory(at: backupURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: backupURL)

            let id = try await rpc.addTorrentFile(data: data, downloadDir: downloadDirectory)
            await refresh()
            let hash = torrents.first(where: { $0.id == id })?.hashString.lowercased() ?? backupURL.lastPathComponent
            upsertSavedDownload(
                SavedDownloadEntry(
                    id: hash,
                    magnet: nil,
                    torrentBackupPath: backupURL.path,
                    downloadDir: downloadDirectory,
                    addedAt: Date()
                )
            )
            startPollingIfNeeded()
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func refresh() async {
        do {
            let list = try await rpc.listTorrents()
            torrents = list.sorted { $0.id > $1.id }
            isRunning = true
            lastError = nil
        } catch {
            if daemonProcess?.isRunning != true {
                isRunning = false
            }
        }
    }

    func togglePause(_ torrent: TransmissionTorrent) {
        Task {
            do {
                if torrent.status == .stopped {
                    try await rpc.startTorrents(ids: [torrent.id])
                } else {
                    try await rpc.stopTorrents(ids: [torrent.id])
                }
                await refresh()
                startPollingIfNeeded()
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func remove(_ torrent: TransmissionTorrent, deleteData: Bool = false) {
        removeSavedDownload(hashOrID: torrent.hashString.lowercased())
        Task {
            do {
                try await rpc.removeTorrents(ids: [torrent.id], deleteLocalData: deleteData)
                await refresh()
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func revealInFinder(_ torrent: TransmissionTorrent) {
        let target = URL(fileURLWithPath: torrent.downloadDir).appendingPathComponent(torrent.name)
        if FileManager.default.fileExists(atPath: target.path) {
            NSWorkspace.shared.activateFileViewerSelecting([target])
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: torrent.downloadDir))
        }
    }

    func chooseDownloadFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.directoryURL = URL(fileURLWithPath: downloadDirectory)
        panel.prompt = "Choisir"
        if panel.runModal() == .OK, let url = panel.url {
            downloadDirectory = url.path
        }
    }

    func startPollingIfNeeded() {
        pollTask?.cancel()
        guard showDownloadsSheet || !torrents.isEmpty else { return }

        pollTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                await self.refresh()
                if !self.showDownloadsSheet && self.activeCount == 0 && self.torrents.isEmpty {
                    break
                }
                try? await Task.sleep(for: .seconds(1.2))
            }
        }
    }

    func checkForEngineUpdate() async {
        if engineVersion.isEmpty, let info = Self.locateDaemonBinary() {
            engineVersion = info.version
        }
        guard let brewPath = Self.locateBrew() else { return }

        let latestVersion = await Task.detached(priority: .utility) { () -> String? in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: brewPath)
            process.arguments = ["outdated", "--json=v2", "transmission-cli"]
            var env = ProcessInfo.processInfo.environment
            env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
            process.environment = env

            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return nil }
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }

            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let formulae = json["formulae"] as? [[String: Any]],
                  let first = formulae.first,
                  let current = first["current_version"] as? String else {
                return nil
            }
            return current
        }.value

        if let latestVersion,
           !latestVersion.isEmpty,
           Self.compareVersions(latestVersion, engineVersion) == .orderedDescending {
            availableEngineUpdate = latestVersion
        } else {
            availableEngineUpdate = nil
        }
    }

    func updateEngine() async {
        guard !isUpdatingEngine, let brewPath = Self.locateBrew() else { return }
        isUpdatingEngine = true
        lastError = nil
        defer { isUpdatingEngine = false }

        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: brewPath)
            process.arguments = ["upgrade", "transmission-cli"]
            var env = ProcessInfo.processInfo.environment
            env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
            process.environment = env
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return false }
            process.waitUntilExit()
            return process.terminationStatus == 0
        }.value

        guard ok else {
            lastError = "Échec de la mise à jour du moteur Transmission"
            return
        }

        // Restart managed daemon cleanly (state is preserved in configDir)
        stopDaemon()
        daemonProcess = nil
        isRunning = false
        _ = await ensureRunning()
        await refresh()
        availableEngineUpdate = nil
    }

    private func restorePersistedDownloads() async {
        let saved = loadSavedDownloads()
        let resumeDir = Self.transmissionConfigDirectory().appendingPathComponent("resume", isDirectory: true)
        let hasResumeFiles = (try? FileManager.default.contentsOfDirectory(atPath: resumeDir.path))?.isEmpty == false

        let alreadyRunning = await rpc.ping()
        guard !saved.isEmpty || hasResumeFiles || alreadyRunning else {
            return
        }

        guard await ensureRunning() else { return }
        await refresh()

        let existingHashes = Set(torrents.map { $0.hashString.lowercased() })
        var readdedAny = false
        for entry in saved {
            let normalizedHash = entry.id.lowercased()
            if existingHashes.contains(normalizedHash) {
                continue
            }
            if let magnet = entry.magnet {
                if (try? await rpc.addTorrent(magnet: magnet, downloadDir: entry.downloadDir)) != nil {
                    readdedAny = true
                }
            } else if let path = entry.torrentBackupPath,
                      let data = try? Data(contentsOf: URL(fileURLWithPath: path)) {
                if (try? await rpc.addTorrentFile(data: data, downloadDir: entry.downloadDir)) != nil {
                    readdedAny = true
                }
            }
        }

        if readdedAny {
            await refresh()
        }
        startPollingIfNeeded()
    }

    private func upsertSavedDownload(_ entry: SavedDownloadEntry) {
        var list = loadSavedDownloads()
        list.removeAll { $0.id.lowercased() == entry.id.lowercased() }
        list.append(entry)
        saveSavedDownloads(list)
    }

    private func removeSavedDownload(hashOrID: String) {
        let target = hashOrID.lowercased()
        var list = loadSavedDownloads()
        for entry in list where entry.id.lowercased() == target {
            if let path = entry.torrentBackupPath {
                try? FileManager.default.removeItem(atPath: path)
            }
        }
        list.removeAll { $0.id.lowercased() == target }
        saveSavedDownloads(list)
    }

    private func loadSavedDownloads() -> [SavedDownloadEntry] {
        let fileURL = Self.savedDownloadsFileURL()
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([SavedDownloadEntry].self, from: data) else {
            return []
        }
        return decoded
    }

    private func saveSavedDownloads(_ entries: [SavedDownloadEntry]) {
        let fileURL = Self.savedDownloadsFileURL()
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private static func appSupportDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent(AppEnvironment.supportFolder, isDirectory: true)
    }

    private static func transmissionConfigDirectory() -> URL {
        appSupportDirectory().appendingPathComponent("transmission", isDirectory: true)
    }

    private static func torrentsBackupDirectory() -> URL {
        appSupportDirectory().appendingPathComponent("torrents", isDirectory: true)
    }

    private static func savedDownloadsFileURL() -> URL {
        appSupportDirectory().appendingPathComponent("downloads.json")
    }

    private static func hasLoopbackPeerBind() -> Bool {
        let url = transmissionConfigDirectory().appendingPathComponent("settings.json")
        guard let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return false
        }
        return (json["bind-address-ipv4"] as? String) == "127.0.0.1"
    }

    private static func patchSettingsJSON(in configDir: URL, defaultTrackers: String) {
        let url = configDir.appendingPathComponent("settings.json")
        var json: [String: Any] = [:]
        if let data = try? Data(contentsOf: url),
           let existing = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            json = existing
        }
        json["bind-address-ipv4"] = "0.0.0.0"
        json["rpc-bind-address"] = "127.0.0.1"
        json["rpc-whitelist"] = "127.0.0.1,::1"
        json["rpc-whitelist-enabled"] = true
        json["rpc-host-whitelist"] = "127.0.0.1,localhost"
        json["rpc-host-whitelist-enabled"] = true
        json["cache-size-mb"] = 32
        json["peer-limit-global"] = 400
        json["peer-limit-per-torrent"] = 80
        json["dht-enabled"] = true
        json["pex-enabled"] = true
        json["utp-enabled"] = true
        json["port-forwarding-enabled"] = true
        json["default-trackers"] = defaultTrackers
        if let updated = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]) {
            try? updated.write(to: url, options: .atomic)
        }
    }

    private func stopDaemon(waitForExit: Bool = false) {
        if let daemonProcess, daemonProcess.isRunning {
            daemonProcess.terminate()
            if waitForExit {
                let deadline = Date().addingTimeInterval(1.5)
                while daemonProcess.isRunning && Date() < deadline {
                    Thread.sleep(forTimeInterval: 0.05)
                }
            }
        }
    }

    private static func locateBrew() -> String? {
        for path in ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"] where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    private static func locateDaemonBinary() -> (url: URL, version: String)? {
        let candidates = [
            Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/transmission-daemon").path,
            "/opt/homebrew/opt/transmission-cli/bin/transmission-daemon",
            "/opt/homebrew/bin/transmission-daemon",
            "/usr/local/bin/transmission-daemon"
        ]
        var best: (url: URL, version: String)?
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            let ver = readVersion(at: path)
            let url = URL(fileURLWithPath: path)
            if let currentBest = best {
                if compareVersions(ver, currentBest.version) == .orderedDescending {
                    best = (url, ver)
                }
            } else {
                best = (url, ver)
            }
        }
        return best
    }

    private static func readVersion(at path: String) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["--version"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return "0" }
        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        guard let range = output.range(of: #"\d+(?:\.\d+)+"#, options: .regularExpression) else {
            return "0"
        }
        return String(output[range])
    }

    private static func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let lParts = lhs.split(separator: ".").compactMap { Int($0) }
        let rParts = rhs.split(separator: ".").compactMap { Int($0) }
        let count = max(lParts.count, rParts.count)
        for i in 0..<count {
            let l = i < lParts.count ? lParts[i] : 0
            let r = i < rParts.count ? rParts[i] : 0
            if l < r { return .orderedAscending }
            if l > r { return .orderedDescending }
        }
        return .orderedSame
    }
}
