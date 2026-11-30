import Foundation

/// Transmission torrent state codes returned by `torrent-get`.
public enum TransmissionStatus: Int, Sendable, Codable {
    case stopped = 0
    case checkWait = 1
    case check = 2
    case downloadWait = 3
    case download = 4
    case seedWait = 5
    case seed = 6

    public var label: String {
        switch self {
        case .stopped: return "En pause"
        case .checkWait: return "Vérification en attente"
        case .check: return "Vérification…"
        case .downloadWait: return "En file d'attente"
        case .download: return "Téléchargement"
        case .seedWait: return "Partage en attente"
        case .seed: return "Terminé • Partage"
        }
    }

    public var isActive: Bool {
        self == .download || self == .check || self == .downloadWait || self == .checkWait
    }
}

/// Snapshot of a torrent managed by the Transmission RPC daemon.
public struct TransmissionTorrent: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let hashString: String
    public let status: TransmissionStatus
    public let percentDone: Double
    public let totalSize: Int64
    public let rateDownload: Int64
    public let rateUpload: Int64
    public let eta: Int
    public let peersConnected: Int
    public let downloadDir: String
    public let errorString: String

    public init(
        id: Int,
        name: String,
        hashString: String,
        status: TransmissionStatus,
        percentDone: Double,
        totalSize: Int64,
        rateDownload: Int64,
        rateUpload: Int64,
        eta: Int,
        peersConnected: Int,
        downloadDir: String,
        errorString: String
    ) {
        self.id = id
        self.name = name
        self.hashString = hashString
        self.status = status
        self.percentDone = percentDone
        self.totalSize = totalSize
        self.rateDownload = rateDownload
        self.rateUpload = rateUpload
        self.eta = eta
        self.peersConnected = peersConnected
        self.downloadDir = downloadDir
        self.errorString = errorString
    }
}

public enum TransmissionRPCError: Error, LocalizedError, Sendable {
    case invalidEndpoint
    case httpStatus(Int)
    case rpcFailure(String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .invalidEndpoint:
            return "Adresse RPC Transmission invalide"
        case .httpStatus(let code):
            return "Erreur HTTP Transmission (\(code))"
        case .rpcFailure(let msg):
            return "Transmission : \(msg)"
        case .invalidResponse:
            return "Réponse RPC Transmission invalide"
        }
    }
}

/// Lightweight JSON-RPC client for Transmission (`transmission-daemon /transmission/rpc`).
public actor TransmissionRPCClient {
    private let endpoint: URL
    private let session: URLSession
    private var sessionID: String?

    public init(port: Int = 19091, host: String = "127.0.0.1") {
        self.endpoint = URL(string: "http://\(host):\(port)/transmission/rpc")!
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        self.session = URLSession(configuration: config)
    }

    public func ping() async -> Bool {
        do {
            _ = try await call(method: "session-get", arguments: ["fields": ["version"]])
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    public func addTorrent(magnet: String, downloadDir: String) async throws -> Int? {
        let obj = try await call(
            method: "torrent-add",
            arguments: [
                "filename": magnet,
                "download-dir": downloadDir,
                "paused": false
            ]
        )
        return Self.extractAddedID(from: obj)
    }

    @discardableResult
    public func addTorrentFile(data: Data, downloadDir: String) async throws -> Int? {
        let obj = try await call(
            method: "torrent-add",
            arguments: [
                "metainfo": data.base64EncodedString(),
                "download-dir": downloadDir,
                "paused": false
            ]
        )
        return Self.extractAddedID(from: obj)
    }

    private static func extractAddedID(from obj: [String: Any]) -> Int? {
        if let args = obj["arguments"] as? [String: Any] {
            if let added = args["torrent-added"] as? [String: Any], let id = added["id"] as? Int {
                return id
            }
            if let dup = args["torrent-duplicate"] as? [String: Any], let id = dup["id"] as? Int {
                return id
            }
        }
        return nil
    }

    public func listTorrents() async throws -> [TransmissionTorrent] {
        let fields = [
            "id", "name", "hashString", "status", "percentDone",
            "totalSize", "rateDownload", "rateUpload", "eta",
            "peersConnected", "downloadDir", "errorString"
        ]
        let obj = try await call(method: "torrent-get", arguments: ["fields": fields])
        guard let args = obj["arguments"] as? [String: Any],
              let rawList = args["torrents"] as? [[String: Any]] else {
            return []
        }
        return rawList.compactMap { Self.parseTorrent($0) }
    }

    public func startTorrents(ids: [Int]) async throws {
        _ = try await call(method: "torrent-start", arguments: ["ids": ids])
    }

    public func stopTorrents(ids: [Int]) async throws {
        _ = try await call(method: "torrent-stop", arguments: ["ids": ids])
    }

    public func removeTorrents(ids: [Int], deleteLocalData: Bool = false) async throws {
        _ = try await call(
            method: "torrent-remove",
            arguments: [
                "ids": ids,
                "delete-local-data": deleteLocalData
            ]
        )
    }

    static func parseTorrent(_ dict: [String: Any]) -> TransmissionTorrent? {
        guard let id = dict["id"] as? Int else { return nil }
        let name = (dict["name"] as? String) ?? "Torrent #\(id)"
        let hashString = (dict["hashString"] as? String) ?? ""
        let statusRaw = (dict["status"] as? Int) ?? 0
        let status = TransmissionStatus(rawValue: statusRaw) ?? .stopped
        let percentDone = (dict["percentDone"] as? Double) ?? 0
        let totalSize = (dict["totalSize"] as? NSNumber)?.int64Value ?? 0
        let rateDownload = (dict["rateDownload"] as? NSNumber)?.int64Value ?? 0
        let rateUpload = (dict["rateUpload"] as? NSNumber)?.int64Value ?? 0
        let eta = (dict["eta"] as? Int) ?? -1
        let peersConnected = (dict["peersConnected"] as? Int) ?? 0
        let downloadDir = (dict["downloadDir"] as? String) ?? ""
        let errorString = (dict["errorString"] as? String) ?? ""

        return TransmissionTorrent(
            id: id,
            name: name,
            hashString: hashString,
            status: status,
            percentDone: percentDone,
            totalSize: totalSize,
            rateDownload: rateDownload,
            rateUpload: rateUpload,
            eta: eta,
            peersConnected: peersConnected,
            downloadDir: downloadDir,
            errorString: errorString
        )
    }

    private func call(method: String, arguments: [String: Any]) async throws -> [String: Any] {
        let payload: [String: Any] = [
            "method": method,
            "arguments": arguments
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)

        for attempt in 0..<2 {
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if let sessionID {
                request.setValue(sessionID, forHTTPHeaderField: "X-Transmission-Session-Id")
            }

            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw TransmissionRPCError.invalidResponse
            }

            if http.statusCode == 409, attempt == 0 {
                if let newSessionID = http.value(forHTTPHeaderField: "X-Transmission-Session-Id") {
                    self.sessionID = newSessionID
                    continue
                }
            }

            guard (200..<300).contains(http.statusCode) else {
                throw TransmissionRPCError.httpStatus(http.statusCode)
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                throw TransmissionRPCError.invalidResponse
            }

            let result = (json["result"] as? String) ?? ""
            if result != "success" {
                throw TransmissionRPCError.rpcFailure(result.isEmpty ? "échec inconnu" : result)
            }
            return json
        }

        throw TransmissionRPCError.invalidResponse
    }
}
