// mTORRENT — mise à jour depuis les releases GitHub : recherche, téléchargement, vérification de la signature, remplacement.
import AppKit
import Foundation
import Observation
import TorkCore

@MainActor
@Observable
final class Updater {
    static let shared = Updater()

    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(version: String)
        case downloading
        case failed(errorKey: String)
    }

    private static let repo = "starbudweiser/mTORRENT"
    private static let teamID = "35KLMK53PN"          // seule signature acceptée pour une mise à jour
    private let interval: TimeInterval = 24 * 3600

    private(set) var state: State = .idle
    var autoUpdate: Bool = UserDefaults.standard.object(forKey: "autoUpdate") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoUpdate, forKey: "autoUpdate") }
    }
    /// Vrai tant qu'un traitement est en cours : aucune installation pendant ce temps.
    @ObservationIgnored var isBusy: () -> Bool = { false }
    @ObservationIgnored private var assetURL: URL?
    @ObservationIgnored private var availableVersion = ""
    @ObservationIgnored private var scheduler: Task<Void, Never>?

    var busy: Bool { isBusy() }

    /// Planificateur : une recherche par jour, installation automatique dès qu'aucun traitement ne tourne.
    func start() {
        guard !AppEnvironment.isDev, scheduler == nil else { return }
        scheduler = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                await self?.tick()
                try? await Task.sleep(for: .seconds(600))
            }
        }
    }

    private func tick() async {
        guard autoUpdate else { return }
        let last = UserDefaults.standard.object(forKey: "updateLastCheck") as? Date ?? .distantPast
        switch state {
        case .idle, .upToDate, .failed:
            if Date().timeIntervalSince(last) > interval { await check() }
        default:
            break
        }
        if case .available = state, !busy { await install() }
    }

    func check() async {
        guard state != .checking, state != .downloading else { return }
        state = .checking
        do {
            var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 20
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else { throw UpdateError.noRelease }
            UserDefaults.standard.set(Date(), forKey: "updateLastCheck")
            guard VersionCompare.isNewer(tag, than: AppEnvironment.version) else { state = .upToDate; return }
            let assets = json["assets"] as? [[String: Any]] ?? []
            guard let link = assets.first(where: { ($0["name"] as? String)?.hasSuffix(".zip") == true })?["browser_download_url"] as? String,
                  let url = URL(string: link) else { throw UpdateError.noRelease }
            assetURL = url
            availableVersion = tag.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            state = .available(version: availableVersion)
        } catch {
            state = .failed(errorKey: (error as? UpdateError)?.key ?? UpdateError.download.key)
        }
    }

    /// Télécharge la nouvelle version, vérifie sa signature, puis remplace l'appli et la relance.
    func install() async {
        guard !AppEnvironment.isDev, case .available = state, let url = assetURL, !busy else { return }
        state = .downloading
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("mTORRENT-update-\(UUID().uuidString)")
        do {
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            let (temporary, response) = try await URLSession.shared.download(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.download }
            let zip = work.appendingPathComponent("update.zip")
            try FileManager.default.moveItem(at: temporary, to: zip)
            let out = work.appendingPathComponent("out")
            guard await Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, out.path]) else { throw UpdateError.download }
            let app = out.appendingPathComponent("mTORRENT.app")
            try await Self.verify(app)
            if busy { state = .available(version: availableVersion); return }   // un traitement a démarré entre-temps
            try Self.swapAndRelaunch(new: app, work: work)
        } catch {
            try? FileManager.default.removeItem(at: work)
            state = .failed(errorKey: (error as? UpdateError)?.key ?? UpdateError.download.key)
        }
    }

    enum UpdateError: Error {
        case noRelease, download, badSignature, badVersion
        var key: String {
            switch self {
            case .noRelease: return "upd.err.none"
            case .download: return "upd.err.download"
            case .badSignature: return "upd.err.signature"
            case .badVersion: return "upd.err.version"
            }
        }
    }

    /// La nouvelle appli doit être intacte, signée Developer ID par la même équipe, du même identifiant et plus récente.
    private static func verify(_ app: URL) async throws {
        let requirement = "-R=anchor apple generic and certificate leaf[subject.OU] = \"\(teamID)\""
        guard await run("/usr/bin/codesign", ["--verify", "--deep", "--strict", requirement, app.path]) else {
            throw UpdateError.badSignature
        }
        guard let plist = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist")),
              plist["CFBundleIdentifier"] as? String == Bundle.main.bundleIdentifier,
              let version = plist["CFBundleShortVersionString"] as? String,
              VersionCompare.isNewer(version, than: AppEnvironment.version) else { throw UpdateError.badVersion }
    }

    /// Un script détaché attend la fin de l'appli, remplace le paquet (l'ancien revient si la copie échoue) et relance.
    private static func swapAndRelaunch(new: URL, work: URL) throws {
        let script = work.appendingPathComponent("swap.sh")
        let body = """
        #!/bin/sh
        # $1 = appli installée, $2 = nouvelle appli, $3 = dossier de travail, $4 = processus à attendre
        while kill -0 "$4" 2>/dev/null; do sleep 0.3; done
        mv "$1" "$3/previous.app" || exit 1
        if /usr/bin/ditto "$2" "$1"; then :; else rm -rf "$1"; mv "$3/previous.app" "$1"; fi
        /usr/bin/open -g "$1"
        rm -rf "$3"
        """
        try body.write(to: script, atomically: true, encoding: .utf8)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [script.path, Bundle.main.bundlePath, new.path, work.path, "\(ProcessInfo.processInfo.processIdentifier)"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        NSApp.terminate(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { exit(0) }     // terminate() peut rester sans effet derrière une feuille modale
    }

    private static func run(_ executable: String, _ arguments: [String]) async -> Bool {
        await Task.detached(priority: .utility) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return false }
            process.waitUntilExit()
            return process.terminationStatus == 0
        }.value
    }
}
