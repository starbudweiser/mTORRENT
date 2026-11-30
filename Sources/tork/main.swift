import Foundation
import TorkCore

private let appVersion = "0.1.0-swift"

private enum ANSI {
    static let reset = "\u{001B}[0m"
    static let bold = "\u{001B}[1m"
    static let dim = "\u{001B}[2m"
    static let cyan = "\u{001B}[36m"
    static let green = "\u{001B}[32m"
    static let yellow = "\u{001B}[33m"
    static let red = "\u{001B}[31m"
    static let magenta = "\u{001B}[35m"
}

private func printBanner() {
    print("""
    \(ANSI.cyan) /\\_/\\
    ( ^.^ )\(ANSI.reset)  \(ANSI.bold)mTORRENT\(ANSI.reset) — terminal torrent search
    \(ANSI.cyan) > ^ <\(ANSI.reset)
    """)
}

private func printHelp() {
    print("""
    tork-swift \(appVersion) - terminal torrent search

    Usage:
      tork                        Start interactive search shell
      tork search <query>         Search providers and print ranked results
      tork books <query>          Search books, comics & audiobooks (EPUB, PDF, CBZ, MP3...)
      tork <query>                Shorthand for search
      tork doctor                 Check provider reachability and latency
      tork -h | --help            Show this help
      tork -v | --version         Show version
    """)
}

private func printResults(_ report: SearchReport, limit: Int = 25) {
    print("")
    if report.results.isEmpty {
        print("\(ANSI.yellow)No results for \"\(report.query)\" (\(report.durationMs) ms).\(ANSI.reset)")
    } else {
        let shown = Array(report.results.prefix(limit))
        print("\(ANSI.bold)Found \(report.results.count) results\(ANSI.reset) in \(report.durationMs) ms (showing \(shown.count)):\n")
        for (idx, item) in shown.enumerated() {
            let num = String(format: "%2d", idx + 1)
            let size = Magnet.formatBytes(item.sizeBytes)
            let sources = item.sources.joined(separator: ",")
            let tags = item.tags.isEmpty ? "" : " \(ANSI.magenta)[\(item.tags.joined(separator: " "))]\(ANSI.reset)"
            let trust = item.trusted ? " \(ANSI.green)✓\(ANSI.reset)" : ""
            print(" \(ANSI.cyan)\(num).\(ANSI.reset) \(ANSI.bold)\(item.title)\(ANSI.reset)\(trust)\(tags)")
            print("     \(ANSI.green)▲ \(item.seeders)\(ANSI.reset)  \(ANSI.dim)▼ \(item.leechers)  •  \(size)  •  \(sources)  •  score \(String(format: "%.1f", item.score))\(ANSI.reset)")
        }
    }

    if !report.providerErrors.isEmpty {
        print("")
        for (provider, err) in report.providerErrors.sorted(by: { $0.key < $1.key }) {
            print("\(ANSI.red)[!] \(provider): \(err)\(ANSI.reset)")
        }
    }
    print("")
}

private func copyToClipboard(_ text: String) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/pbcopy")
    let pipe = Pipe()
    process.standardInput = pipe
    do {
        try process.run()
        if let data = text.data(using: .utf8) {
            pipe.fileHandleForWriting.write(data)
        }
        pipe.fileHandleForWriting.closeFile()
        process.waitUntilExit()
        return process.terminationStatus == 0
    } catch {
        return false
    }
}

private func openMagnet(_ magnet: String) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    process.arguments = [magnet]
    do {
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus == 0
    } catch {
        return false
    }
}

private func runDoctor(aggregator: Aggregator) async -> Int32 {
    print("Checking providers...")
    let checks = await aggregator.doctor()
    var anyFailed = false
    for check in checks {
        if check.ok {
            print(" \(ANSI.green)✓\(ANSI.reset) \(check.provider.padding(toLength: 10, withPad: " ", startingAt: 0)) \(check.latencyMs) ms (\(check.sampleCount) items)")
        } else {
            anyFailed = true
            print(" \(ANSI.red)✗\(ANSI.reset) \(check.provider.padding(toLength: 10, withPad: " ", startingAt: 0)) \(check.latencyMs) ms — \(check.error ?? "error")")
        }
    }
    return anyFailed ? 1 : 0
}

private func runInteractive(aggregator: Aggregator) async {
    printBanner()
    print("\(ANSI.dim)Commands: <query> | books <query> | c <n> copy | o <n> open | i <n> inspect | doctor | q quit\(ANSI.reset)\n")

    var lastResults: [TorrentResult] = []

    while true {
        print("\(ANSI.cyan)tork>\(ANSI.reset) ", terminator: "")
        fflush(stdout)
        guard let line = readLine() else { break }
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { continue }

        if trimmed == "q" || trimmed == "quit" || trimmed == "exit" {
            break
        }
        if trimmed == "doctor" {
            _ = await runDoctor(aggregator: aggregator)
            print("")
            continue
        }

        let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
        if parts.count == 2, ["c", "o", "i"].contains(parts[0]), let index = Int(parts[1]), index >= 1, index <= lastResults.count {
            let item = lastResults[index - 1]
            switch parts[0] {
            case "c":
                if copyToClipboard(item.magnet) {
                    print("\(ANSI.green)Copied magnet for #\(index) to clipboard.\(ANSI.reset)")
                } else {
                    print("\(ANSI.red)Failed to copy to clipboard.\(ANSI.reset)")
                }
            case "o":
                if openMagnet(item.magnet) {
                    print("\(ANSI.green)Opened magnet for #\(index).\(ANSI.reset)")
                } else {
                    print("\(ANSI.red)Failed to open magnet.\(ANSI.reset)")
                }
            case "i":
                print("\n\(ANSI.bold)\(item.title)\(ANSI.reset)")
                print("InfoHash : \(item.infoHash)")
                print("Size     : \(Magnet.formatBytes(item.sizeBytes))")
                print("Seeders  : \(item.seeders) / Leechers: \(item.leechers)")
                print("Sources  : \(item.sources.joined(separator: ", "))")
                print("Trackers : \(item.trackers.count)")
                print("Magnet   : \(item.magnet)\n")
            default:
                break
            }
            continue
        }

        if parts.count == 2 && parts[0] == "books" {
            let bookQuery = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            if !bookQuery.isEmpty {
                print("\(ANSI.dim)Searching books/comics/audiobooks...\(ANSI.reset)")
                let report = await aggregator.search(query: bookQuery, scope: .books)
                lastResults = report.results
                printResults(report)
            }
            continue
        }

        print("\(ANSI.dim)Searching...\(ANSI.reset)")
        let report = await aggregator.search(query: trimmed)
        lastResults = report.results
        printResults(report)
    }
}

@main
struct TorkCLI {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        let aggregator = Aggregator()

        if args.isEmpty {
            await runInteractive(aggregator: aggregator)
            return
        }

        switch args[0] {
        case "-h", "--help", "help":
            printHelp()
        case "-v", "--version", "version":
            print("tork-swift \(appVersion)")
        case "doctor":
            let code = await runDoctor(aggregator: aggregator)
            exit(code)
        case "search":
            let query = args.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if query.isEmpty {
                fputs("tork: missing search query\n", stderr)
                exit(1)
            }
            let report = await aggregator.search(query: query)
            printResults(report)
        case "books":
            let query = args.dropFirst().joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if query.isEmpty {
                fputs("tork: missing search query\n", stderr)
                exit(1)
            }
            let report = await aggregator.search(query: query, scope: .books)
            printResults(report)
        default:
            let query = args.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            let report = await aggregator.search(query: query)
            printResults(report)
        }
    }
}
