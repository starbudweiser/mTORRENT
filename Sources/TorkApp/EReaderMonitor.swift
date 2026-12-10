import AppKit
import Foundation
import Observation
import TorkCore

struct EReaderDevice: Equatable, Sendable {
    let volume: URL
    let model: String
    let firmware: String
    let freeBytes: Int64
    let totalBytes: Int64
    let isKobo: Bool
}

@MainActor
@Observable
final class EReaderMonitor {
    var device: EReaderDevice?
    var customDestination: URL? {
        didSet {
            if let customDestination {
                UserDefaults.standard.set(customDestination.path, forKey: "ereader.customDestination")
            } else {
                UserDefaults.standard.removeObject(forKey: "ereader.customDestination")
            }
        }
    }
    var isSending: Bool = false
    var sendError: String?
    var lastSentURL: URL?
    @ObservationIgnored var onDeviceChange: (() -> Void)?

    private var mountObserver: NSObjectProtocol?
    private var unmountObserver: NSObjectProtocol?

    var activeDestinationName: String? {
        if let device { return device.model }
        if let customDestination { return customDestination.lastPathComponent }
        return nil
    }

    var canSend: Bool {
        device != nil || customDestination != nil
    }

    init() {
        if let savedPath = UserDefaults.standard.string(forKey: "ereader.customDestination"), !savedPath.isEmpty {
            self.customDestination = URL(fileURLWithPath: savedPath)
        }
        refresh()
        let nc = NSWorkspace.shared.notificationCenter
        mountObserver = nc.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        unmountObserver = nc.addObserver(forName: NSWorkspace.didUnmountNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    func refresh() {
        let previous = device
        device = Self.detectKobo()
        if device != nil, previous == nil { onDeviceChange?() }
    }

    func chooseCustomDestination() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        if let customDestination {
            panel.directoryURL = customDestination
        } else if let device {
            panel.directoryURL = device.volume
        }
        panel.prompt = L10n.t("panel.select")
        if panel.runModal() == .OK, let url = panel.url {
            customDestination = url
            sendError = nil
        }
    }

    func clearCustomDestination() {
        customDestination = nil
    }

    func send(
        epubURL: URL,
        title: String,
        author: String,
        convertToKepub: Bool,
        ejectAfter: Bool
    ) async -> URL? {
        guard !isSending else { return nil }
        isSending = true
        sendError = nil
        lastSentURL = nil
        defer { isSending = false }

        do {
            var sourceURL = epubURL
            var cleanupTemp: URL?
            defer {
                if let cleanupTemp {
                    try? FileManager.default.removeItem(at: cleanupTemp)
                }
            }

            let isAlreadyKepub = sourceURL.lastPathComponent.lowercased().hasSuffix(".kepub.epub")
            if convertToKepub && !isAlreadyKepub && EpubConverter.isKepubifyAvailable {
                let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("mtorrent-send-\(UUID().uuidString)", isDirectory: true)
                try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
                cleanupTemp = tempDir
                sourceURL = try await EpubConverter.convertToKepub(inputEPUB: epubURL, outputDirectory: tempDir)
            }

            let cleanTitle = Self.cleanFilename(title.isEmpty ? epubURL.deletingPathExtension().lastPathComponent : title)
            let ext = sourceURL.lastPathComponent.lowercased().hasSuffix(".kepub.epub") ? "kepub.epub" : "epub"

            let destFolder: URL
            if let customDestination {
                destFolder = customDestination
            } else if let device {
                destFolder = device.volume
            } else {
                sendError = L10n.t("ereader.noTarget")
                return nil
            }

            let targetURL = destFolder.appendingPathComponent("\(cleanTitle).\(ext)")

            let fromURL = sourceURL
            try await Task.detached(priority: .userInitiated) {
                let fm = FileManager.default
                try fm.createDirectory(at: destFolder, withIntermediateDirectories: true)
                if fm.fileExists(atPath: targetURL.path) {
                    try fm.removeItem(at: targetURL)
                }
                try fm.copyItem(at: fromURL, to: targetURL)

                let srcSize = (try? fm.attributesOfItem(atPath: fromURL.path)[.size] as? Int64) ?? 0
                let dstSize = (try? fm.attributesOfItem(atPath: targetURL.path)[.size] as? Int64) ?? -1
                if srcSize != dstSize {
                    throw EpubConversionError.zipPackagingFailed(L10n.t("ereader.sizeMismatch"))
                }
            }.value

            lastSentURL = targetURL

            if ejectAfter, let device {
                try? NSWorkspace.shared.unmountAndEjectDevice(at: device.volume)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                    self?.refresh()
                }
            } else {
                refresh()
            }

            return targetURL
        } catch {
            sendError = error.localizedDescription
            return nil
        }
    }

    nonisolated static func detectKobo() -> EReaderDevice? {
        let keys: [URLResourceKey] = [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeTotalCapacityKey
        ]
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []

        for volume in volumes {
            let versionFile = volume.appendingPathComponent(".kobo/version")
            guard let text = try? String(contentsOf: versionFile, encoding: .utf8) else { continue }
            let fields = text.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: ",")
            let serial = fields.first ?? ""
            let models: [String: String] = [
                "N428": "Kobo Libra Colour",
                "N418": "Kobo Libra 2",
                "N873": "Kobo Libra H2O",
                "N605": "Kobo Clara 2E",
                "N367": "Kobo Clara HD",
                "N306": "Kobo Nia",
                "N709": "Kobo Clara BW",
                "N708": "Kobo Clara Colour",
                "N506": "Kobo Elipsa"
            ]
            let model = models[String(serial.prefix(4))] ?? "Kobo"
            let firmware = fields.first {
                $0.range(of: #"^\d+\.\d+\.\d+$"#, options: .regularExpression) != nil
                    && $0.split(separator: ".").first.flatMap { Int($0) }.map { $0 > 3 } == true
            } ?? ""
            let rv = try? volume.resourceValues(forKeys: Set(keys))
            let importantFree = Int64(rv?.volumeAvailableCapacityForImportantUsage ?? 0)
            let fallbackFree = Int64(rv?.volumeAvailableCapacity ?? 0)
            let free = importantFree > 0 ? importantFree : fallbackFree
            let total = Int64(rv?.volumeTotalCapacity ?? 0)

            return EReaderDevice(
                volume: volume,
                model: model,
                firmware: firmware,
                freeBytes: free,
                totalBytes: total,
                isKobo: true
            )
        }
        return nil
    }

    private static func cleanFilename(_ name: String) -> String {
        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t")
        let cleaned = name.components(separatedBy: bad)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ".")))
        return String(cleaned.prefix(110))
    }
}
