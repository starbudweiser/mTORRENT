import Foundation

public enum MkvConversionMode: String, CaseIterable, Sendable, Identifiable {
    case fast
    case compatible

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .fast: return "Rapide (Remux)"
        case .compatible: return "Compatibilité max"
        }
    }

    public var description: String {
        switch self {
        case .fast:
            return "Copie directe vidéo/audio sans ré-encodage (ultra-rapide, qualité identique à la source)."
        case .compatible:
            return "Vidéo inchangée (si H.264/HEVC), audio converti en AAC stéréo pour une lecture universelle."
        }
    }
}

public enum MkvSubtitleMode: String, CaseIterable, Sendable, Identifiable {
    case convertText
    case none

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .convertText: return "Sous-titres (mov_text)"
        case .none: return "Sans sous-titres"
        }
    }
}

public struct MkvProbeInfo: Sendable, Equatable {
    public struct StreamInfo: Sendable, Equatable {
        public let index: Int
        public let codecType: String
        public let codecName: String

        public init(index: Int, codecType: String, codecName: String) {
            self.index = index
            self.codecType = codecType
            self.codecName = codecName
        }
    }

    public let durationSeconds: Double?
    public let streams: [StreamInfo]

    public init(durationSeconds: Double?, streams: [StreamInfo]) {
        self.durationSeconds = durationSeconds
        self.streams = streams
    }
}

public enum MkvConverterError: LocalizedError, Sendable {
    case ffmpegNotFound
    case inputNotFound(String)
    case processFailed(Int32, String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .ffmpegNotFound:
            return "ffmpeg introuvable. Installez-le via Homebrew (brew install ffmpeg)."
        case .inputNotFound(let name):
            return "Fichier introuvable : \(name)"
        case .processFailed(let code, let detail):
            let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Échec ffmpeg (code \(code))." : "Échec ffmpeg (\(code)) : \(trimmed)"
        case .cancelled:
            return "Conversion annulée."
        }
    }
}

public enum MkvConverter {
    private static let mp4CompatibleVideoCodecs: Set<String> = ["h264", "hevc", "h265", "mpeg4", "av1"]
    private static let mp4CompatibleAudioCodecs: Set<String> = ["aac", "mp3", "ac3", "eac3", "alac"]
    private static let textSubtitleCodecs: Set<String> = ["subrip", "srt", "ass", "ssa", "webvtt", "mov_text", "text"]

    public static func locateBinary(_ name: String) -> URL? {
        let candidates = [
            "/opt/homebrew/bin/\(name)",
            "/usr/local/bin/\(name)",
            "/usr/bin/\(name)"
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let full = "\(dir)/\(name)"
                if FileManager.default.isExecutableFile(atPath: full) {
                    return URL(fileURLWithPath: full)
                }
            }
        }
        return nil
    }

    public static func uniqueOutputURL(for inputURL: URL, outputDirectory: URL? = nil) -> URL {
        let folder = outputDirectory ?? inputURL.deletingLastPathComponent()
        let baseName = inputURL.deletingPathExtension().lastPathComponent
        var candidate = folder.appendingPathComponent("\(baseName).mp4")
        var suffix = 1
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(baseName) (\(suffix)).mp4")
            suffix += 1
        }
        return candidate
    }

    public static func probe(inputURL: URL) async -> MkvProbeInfo? {
        guard let ffprobeURL = locateBinary("ffprobe") else { return nil }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let proc = Process()
                proc.executableURL = ffprobeURL
                proc.arguments = [
                    "-v", "quiet",
                    "-print_format", "json",
                    "-show_format",
                    "-show_streams",
                    inputURL.path
                ]
                let pipe = Pipe()
                proc.standardOutput = pipe
                proc.standardError = FileHandle.nullDevice
                do {
                    try proc.run()
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    proc.waitUntilExit()
                    guard proc.terminationStatus == 0 else {
                        continuation.resume(returning: nil)
                        return
                    }
                    continuation.resume(returning: parseProbeJSON(data))
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    public static func parseProbeJSON(_ data: Data) -> MkvProbeInfo? {
        struct RawProbe: Decodable {
            struct RawFormat: Decodable {
                let duration: String?
            }
            struct RawStream: Decodable {
                let index: Int
                let codec_type: String?
                let codec_name: String?
            }
            let format: RawFormat?
            let streams: [RawStream]?
        }
        guard let decoded = try? JSONDecoder().decode(RawProbe.self, from: data) else { return nil }
        let duration = decoded.format?.duration.flatMap(Double.init)
        let streams = (decoded.streams ?? []).map {
            MkvProbeInfo.StreamInfo(
                index: $0.index,
                codecType: ($0.codec_type ?? "").lowercased(),
                codecName: ($0.codec_name ?? "").lowercased()
            )
        }
        return MkvProbeInfo(durationSeconds: duration, streams: streams)
    }

    /// Builds ffmpeg CLI arguments for fast lossless remuxing or maximum compatibility MP4 output.
    public static func buildFFmpegArguments(
        inputURL: URL,
        outputURL: URL,
        mode: MkvConversionMode,
        subtitleMode: MkvSubtitleMode,
        probe: MkvProbeInfo?
    ) -> [String] {
        var args: [String] = [
            "-y",
            "-hide_banner",
            "-loglevel", "error",
            "-i", inputURL.path
        ]

        let videoStreams = probe?.streams.filter { $0.codecType == "video" } ?? []
        let audioStreams = probe?.streams.filter { $0.codecType == "audio" } ?? []
        let subtitleStreams = probe?.streams.filter { $0.codecType == "subtitle" } ?? []

        // Stream mapping: video + audio + compatible text subtitles (skip bitmap subtitles like PGS/VobSub)
        if probe != nil {
            if !videoStreams.isEmpty {
                args.append(contentsOf: ["-map", "0:v:0"])
            }
            if !audioStreams.isEmpty {
                args.append(contentsOf: ["-map", "0:a"])
            }
            if subtitleMode == .convertText {
                let textSubs = subtitleStreams.filter { textSubtitleCodecs.contains($0.codecName) }
                for sub in textSubs {
                    args.append(contentsOf: ["-map", "0:\(sub.index)"])
                }
            }
        } else {
            args.append(contentsOf: ["-map", "0:v:0?", "-map", "0:a?"])
            if subtitleMode == .convertText {
                args.append(contentsOf: ["-map", "0:s?"])
            }
        }

        // Video codec: always copy unless compatibility mode encounters a non-MP4 video codec
        let firstVideoCodec = videoStreams.first?.codecName ?? ""
        if mode == .compatible, !firstVideoCodec.isEmpty, !mp4CompatibleVideoCodecs.contains(firstVideoCodec) {
            args.append(contentsOf: ["-c:v", "libx264", "-crf", "18", "-preset", "veryfast", "-pix_fmt", "yuv420p"])
        } else {
            args.append(contentsOf: ["-c:v", "copy"])
        }

        // Audio codec
        switch mode {
        case .fast:
            let hasIncompatibleAudio = audioStreams.contains { !mp4CompatibleAudioCodecs.contains($0.codecName) }
            if hasIncompatibleAudio {
                args.append(contentsOf: ["-c:a", "aac", "-b:a", "256k"])
            } else {
                args.append(contentsOf: ["-c:a", "copy"])
            }
        case .compatible:
            args.append(contentsOf: ["-c:a", "aac", "-b:a", "256k", "-ac", "2"])
        }

        // Subtitles
        if subtitleMode == .none {
            args.append("-sn")
        } else {
            let hasTextSub = probe == nil || subtitleStreams.contains { textSubtitleCodecs.contains($0.codecName) }
            if hasTextSub {
                args.append(contentsOf: ["-c:s", "mov_text"])
            } else {
                args.append("-sn")
            }
        }

        args.append(contentsOf: [
            "-movflags", "+faststart",
            "-progress", "pipe:1",
            "-nostats",
            outputURL.path
        ])
        return args
    }

    public static func convert(
        inputURL: URL,
        outputDirectory: URL? = nil,
        mode: MkvConversionMode,
        subtitleMode: MkvSubtitleMode,
        onProgress: @Sendable @escaping (Double) -> Void
    ) async throws -> URL {
        guard let ffmpegURL = locateBinary("ffmpeg") else {
            throw MkvConverterError.ffmpegNotFound
        }
        guard FileManager.default.fileExists(atPath: inputURL.path) else {
            throw MkvConverterError.inputNotFound(inputURL.lastPathComponent)
        }

        let probeInfo = await probe(inputURL: inputURL)
        let outputURL = uniqueOutputURL(for: inputURL, outputDirectory: outputDirectory)
        let args = buildFFmpegArguments(
            inputURL: inputURL,
            outputURL: outputURL,
            mode: mode,
            subtitleMode: subtitleMode,
            probe: probeInfo
        )
        let totalDuration = probeInfo?.durationSeconds

        let procBox = LockedProcessBox()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let proc = Process()
                    procBox.set(proc)
                    proc.executableURL = ffmpegURL
                    proc.arguments = args

                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    proc.standardOutput = stdoutPipe
                    proc.standardError = stderrPipe

                    let stderrBox = LockedStringBox()
                    let lineBuffer = LockedStringBox()

                    stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                        let data = handle.availableData
                        guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
                        let lines = lineBuffer.appendAndSplitLines(chunk)
                        if let duration = totalDuration, duration > 0 {
                            for line in lines {
                                if line.hasPrefix("out_time_us="),
                                   let us = Double(line.dropFirst("out_time_us=".count)) {
                                    let ratio = min(0.99, max(0.0, (us / 1_000_000.0) / duration))
                                    onProgress(ratio)
                                } else if line == "progress=end" {
                                    onProgress(1.0)
                                }
                            }
                        }
                    }

                    stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                        let data = handle.availableData
                        guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
                        stderrBox.append(chunk)
                    }

                    do {
                        try proc.run()
                        proc.waitUntilExit()
                        stdoutPipe.fileHandleForReading.readabilityHandler = nil
                        stderrPipe.fileHandleForReading.readabilityHandler = nil

                        if Task.isCancelled {
                            try? FileManager.default.removeItem(at: outputURL)
                            continuation.resume(throwing: MkvConverterError.cancelled)
                            return
                        }

                        if proc.terminationStatus == 0 {
                            onProgress(1.0)
                            continuation.resume(returning: outputURL)
                        } else {
                            try? FileManager.default.removeItem(at: outputURL)
                            let lastLine = stderrBox.value
                                .split(separator: "\n")
                                .last
                                .map(String.init) ?? ""
                            continuation.resume(throwing: MkvConverterError.processFailed(proc.terminationStatus, lastLine))
                        }
                    } catch {
                        stdoutPipe.fileHandleForReading.readabilityHandler = nil
                        stderrPipe.fileHandleForReading.readabilityHandler = nil
                        try? FileManager.default.removeItem(at: outputURL)
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: {
            procBox.terminate()
        }
    }
}

private final class LockedProcessBox: @unchecked Sendable {
    private let lock = NSLock()
    private var process: Process?

    func set(_ proc: Process) {
        lock.lock()
        process = proc
        lock.unlock()
    }

    func terminate() {
        lock.lock()
        let p = process
        lock.unlock()
        if let p, p.isRunning {
            p.terminate()
        }
    }
}

private final class LockedStringBox: @unchecked Sendable {
    private let lock = NSLock()
    private var storage = ""

    var value: String {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func append(_ text: String) {
        lock.lock()
        storage += text
        lock.unlock()
    }

    func appendAndSplitLines(_ text: String) -> [String] {
        lock.lock()
        defer { lock.unlock() }
        storage += text
        var parts = storage.components(separatedBy: "\n")
        storage = parts.popLast() ?? ""
        return parts
    }
}
