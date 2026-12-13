import Foundation
import Testing
@testable import TorkCore

@Suite("TorkCore Tests")
struct TorkCoreTests {
    @Test("Magnet extractInfoHash handles magnet URI and bare hex")
    func testExtractInfoHash() {
        let hash = "0123456789abcdef0123456789abcdef01234567"
        let magnet = "magnet:?xt=urn:btih:\(hash.uppercased())&dn=Ubuntu"
        #expect(Magnet.extractInfoHash(from: magnet) == hash)
        #expect(Magnet.extractInfoHash(from: hash.uppercased()) == hash)
        #expect(Magnet.extractInfoHash(from: "not-a-hash") == nil)
    }

    @Test("Magnet build merges trackers without duplicates")
    func testBuildMagnet() {
        let hash = "0123456789abcdef0123456789abcdef01234567"
        let custom = "udp://custom.tracker:1337/announce"
        let uri = Magnet.build(infoHash: hash, name: "Ubuntu 24.04", trackers: [custom, custom])
        let extracted = Magnet.extractTrackers(from: uri)
        #expect(extracted.first == custom)
        #expect(extracted.filter { $0 == custom }.count == 1)
    }

    @Test("Ranker merges duplicate infoHashes across sources and keeps max seeders")
    func testMergeAndRank() {
        let hash = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        let r1 = TorrentResult(
            title: "Ubuntu 24.04 LTS Desktop amd64",
            infoHash: hash,
            magnet: "magnet:?xt=urn:btih:\(hash)",
            sizeBytes: 5_000_000_000,
            seeders: 120,
            leechers: 10,
            source: "tpb",
            trackers: ["udp://t1.org:1337/announce"]
        )
        let r2 = TorrentResult(
            title: "Ubuntu 24.04 LTS Desktop amd64",
            infoHash: hash,
            magnet: "magnet:?xt=urn:btih:\(hash)",
            sizeBytes: 5_000_000_000,
            seeders: 450,
            leechers: 20,
            source: "knaben",
            trackers: ["udp://t2.org:1337/announce"]
        )

        let ranked = Ranker.mergeAndRank([r1, r2], query: "ubuntu 24.04")
        #expect(ranked.count == 1)
        #expect(ranked[0].seeders == 450)
        #expect(Set(ranked[0].sources) == Set(["tpb", "knaben"]))
        #expect(ranked[0].trackers.contains("udp://t1.org:1337/announce"))
        #expect(ranked[0].trackers.contains("udp://t2.org:1337/announce"))
    }

    @Test("Ranker extracts quality tags and penalizes noisy releases")
    func testTagsAndNoise() {
        let clean = TorrentResult(
            title: "Dune.Part.Two.2024.1080p.WEB-DL.x265.HDR",
            infoHash: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
            magnet: "magnet:?xt=urn:btih:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
            sizeBytes: 3_000_000_000,
            seeders: 200,
            leechers: 10,
            source: "tpb"
        )
        let cam = TorrentResult(
            title: "Dune.Part.Two.2024.HDCAM.x264",
            infoHash: "cccccccccccccccccccccccccccccccccccccccc",
            magnet: "magnet:?xt=urn:btih:cccccccccccccccccccccccccccccccccccccccc",
            sizeBytes: 1_500_000_000,
            seeders: 200,
            leechers: 10,
            source: "tpb"
        )

        let ranked = Ranker.mergeAndRank([cam, clean], query: "Dune Part Two")
        #expect(ranked.count == 2)
        #expect(ranked[0].infoHash == clean.infoHash)
        #expect(ranked[0].tags.contains("1080p"))
        #expect(ranked[0].tags.contains("WEB-DL"))
        #expect(ranked[0].tags.contains("HEVC"))
        #expect(ranked[0].tags.contains("HDR"))
    }

    @Test("PirateBayProvider decodes apibay JSON with stringified numbers and filters sentinel")
    func testPirateBayDecode() throws {
        let json = """
        [
          {
            "id": "0",
            "name": "No results returned",
            "info_hash": "0000000000000000000000000000000000000000",
            "seeders": "0",
            "leechers": "0",
            "size": "0",
            "category": "0",
            "status": ""
          },
          {
            "id": "12345",
            "name": "Debian 12.7 amd64 netinst",
            "info_hash": "0123456789ABCDEF0123456789ABCDEF01234567",
            "seeders": "85",
            "leechers": "4",
            "size": "660602880",
            "category": "400",
            "status": "vip"
          }
        ]
        """.data(using: .utf8)!

        let results = try PirateBayProvider.decodeItems(data: json)
        #expect(results.count == 1)
        #expect(results[0].title == "Debian 12.7 amd64 netinst")
        #expect(results[0].seeders == 85)
        #expect(results[0].trusted == true)
    }

    @Test("NyaaProvider decodes RSS XML")
    func testNyaaDecode() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0" xmlns:nyaa="https://nyaa.si/xmlns/nyaa">
          <channel>
            <item>
              <title>[SubsPlease] Frieren - 01 (1080p)</title>
              <nyaa:seeders>320</nyaa:seeders>
              <nyaa:leechers>12</nyaa:leechers>
              <nyaa:size>1.4 GiB</nyaa:size>
              <nyaa:infoHash>abcdef0123456789abcdef0123456789abcdef01</nyaa:infoHash>
              <nyaa:trusted>Yes</nyaa:trusted>
            </item>
          </channel>
        </rss>
        """.data(using: .utf8)!

        let results = try NyaaProvider.decodeRSS(data: xml)
        #expect(results.count == 1)
        #expect(results[0].seeders == 320)
        #expect(results[0].trusted == true)
        #expect(results[0].sizeBytes > 1_400_000_000)
    }

    @Test("Ranker extracts book, comic, and audiobook format tags")
    func testBookAndAudioTags() {
        let epubTags = Ranker.extractTags(from: "Dune - Frank Herbert (EPUB PDF MOBI)")
        #expect(epubTags.contains("EPUB"))
        #expect(epubTags.contains("PDF"))
        #expect(epubTags.contains("MOBI"))

        let comicTags = Ranker.extractTags(from: "Asterix Integrale FR [CBZ] [CBR]")
        #expect(comicTags.contains("CBZ"))
        #expect(comicTags.contains("CBR"))

        let audioTags = Ranker.extractTags(from: "Le Seigneur des Anneaux Audiobook MP3 M4B")
        #expect(audioTags.contains("Audio"))
        #expect(audioTags.contains("MP3"))
        #expect(audioTags.contains("M4B"))
    }

    @Test("Providers configure URLs and support flags for books scope")
    func testBooksScopeRouting() {
        let tpbBookURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "dune", scope: .books)
        #expect(tpbBookURL?.absoluteString.contains("cat=601,602") == true)
        #expect(tpbBookURL?.absoluteString.contains("%2C") == false)

        let tpbAllURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "dune", scope: .all)
        #expect(tpbAllURL?.absoluteString.contains("cat=") == false)

        let tpbMovieURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "inception", scope: .movies)
        #expect(tpbMovieURL?.absoluteString.contains("cat=201,202,207,209,211") == true)

        let tpbSeriesURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "severance", scope: .series)
        #expect(tpbSeriesURL?.absoluteString.contains("cat=205,208,212") == true)

        let tpbDocsURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "cosmos", scope: .documentaries)
        #expect(tpbDocsURL?.absoluteString.contains("cat=201,205,207,208,211,212") == true)

        let tpbTVShowsURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "top gear", scope: .tvShows)
        #expect(tpbTVShowsURL?.absoluteString.contains("cat=205,208,212") == true)

        let tpbPCGamesURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "cyberpunk", scope: .pcGames)
        #expect(tpbPCGamesURL?.absoluteString.contains("cat=401") == true)

        let tpbMacGamesURL = PirateBayProvider.buildSearchURL(base: "https://apibay.org", query: "baldurs gate", scope: .macGames)
        #expect(tpbMacGamesURL?.absoluteString.contains("cat=402") == true)

        let nyaaBookURL = NyaaProvider.buildSearchURL(baseURL: "https://nyaa.si", query: "berserk", scope: .books)
        #expect(nyaaBookURL?.absoluteString.contains("c=3_0") == true)

        let nyaa = NyaaProvider()
        #expect(nyaa.supports(scope: .all) == true)
        #expect(nyaa.supports(scope: .books) == true)
        #expect(nyaa.supports(scope: .movies) == false)

        let yts = YTSProvider()
        #expect(yts.supports(scope: .all) == true)
        #expect(yts.supports(scope: .movies) == true)
        #expect(yts.supports(scope: .series) == false)
        #expect(yts.supports(scope: .documentaries) == false)
        #expect(yts.supports(scope: .tvShows) == false)
        #expect(yts.supports(scope: .books) == false)
    }

    @Test("Ranker filters French and English results across file types without false positives")
    func testLanguageFiltering() {
        let frBook = TorrentResult(
            title: "Histoire de France en BD [FR] [EPUB]",
            infoHash: "1111111111111111111111111111111111111111",
            magnet: "magnet:?xt=urn:btih:1111111111111111111111111111111111111111",
            sizeBytes: 10_000_000,
            seeders: 10,
            leechers: 1,
            source: "tpb"
        )
        let enBook = TorrentResult(
            title: "Dune - Frank Herbert (EPUB)",
            infoHash: "2222222222222222222222222222222222222222",
            magnet: "magnet:?xt=urn:btih:2222222222222222222222222222222222222222",
            sizeBytes: 5_000_000,
            seeders: 20,
            leechers: 2,
            source: "tpb"
        )
        let multiMovie = TorrentResult(
            title: "Dune.Part.Two.2024.1080p.MULTI.WEB-DL",
            infoHash: "3333333333333333333333333333333333333333",
            magnet: "magnet:?xt=urn:btih:3333333333333333333333333333333333333333",
            sizeBytes: 3_000_000_000,
            seeders: 50,
            leechers: 5,
            source: "tpb"
        )
        let spanishBook = TorrentResult(
            title: "El Quijote [SPANISH] [PDF]",
            infoHash: "4444444444444444444444444444444444444444",
            magnet: "magnet:?xt=urn:btih:4444444444444444444444444444444444444444",
            sizeBytes: 8_000_000,
            seeders: 15,
            leechers: 1,
            source: "tpb"
        )

        #expect(Ranker.matchesLanguages(frBook, selected: [.french]) == true)
        #expect(Ranker.matchesLanguages(frBook, selected: [.english]) == false)

        #expect(Ranker.matchesLanguages(enBook, selected: [.english]) == true)
        #expect(Ranker.matchesLanguages(enBook, selected: [.french]) == false)

        #expect(Ranker.matchesLanguages(multiMovie, selected: [.french]) == true)
        #expect(Ranker.matchesLanguages(multiMovie, selected: [.english]) == true)

        #expect(Ranker.matchesLanguages(spanishBook, selected: [.french, .english]) == false)
        #expect(Ranker.matchesLanguages(spanishBook, selected: []) == true)

        let frenchBD = TorrentResult(
            title: "Gaston Lagaffe - Intégrale Tome 1 à 19 (CBZ)",
            infoHash: "5555555555555555555555555555555555555555",
            magnet: "magnet:?xt=urn:btih:5555555555555555555555555555555555555555",
            sizeBytes: 900_000_000,
            seeders: 12,
            leechers: 1,
            source: "knaben"
        )
        #expect(Ranker.matchesLanguages(frenchBD, selected: [.french]) == true)
    }

    @Test("Magnet parseHumanSize supports French and English units")
    func testParseHumanSizeFrench() {
        #expect(Magnet.parseHumanSize("302.8Mo") > 300_000_000)
        #expect(Magnet.parseHumanSize("1.1Go") > 1_100_000_000)
        #expect(Magnet.parseHumanSize("512 Ko") == 512 * 1024)
    }

    @Test("KnabenProvider decodes JSON hits")
    func testKnabenDecode() throws {
        let json = """
        {
          "hits": [
            {
              "title": "Dune by Frank Herbert EPUB",
              "hash": "6F68031CA3F8F1ECA9ABAB12B66F21D3F6C45638",
              "bytes": 971983,
              "seeders": 105,
              "liveSeeders": 125,
              "peers": 1,
              "livePeers": 4,
              "category": "Books / EBooks",
              "trackerId": "thepiratebay",
              "magnetUrl": "magnet:?xt=urn:btih:6F68031CA3F8F1ECA9ABAB12B66F21D3F6C45638&tr=udp://tracker.opentrackr.org:1337/announce"
            }
          ]
        }
        """.data(using: .utf8)!

        let results = try KnabenProvider.decodeResponse(data: json)
        #expect(results.count == 1)
        #expect(results[0].title == "Dune by Frank Herbert EPUB")
        #expect(results[0].seeders == 125)
        #expect(results[0].leechers == 4)
        #expect(results[0].source == "knaben")
    }

    @Test("Torrent9Provider parses HTML search rows and magnet link")
    func testTorrent9Parse() {
        let html = """
        <table>
          <tbody>
            <tr>
              <td><i class="fa fa-tv"></i> <a title="Dune: Prophecy S01E05 FRENCH HDTV 2024" href="/torrent/122434/dune-prophecy">Dune</a></td>
              <td>17/12/2024</td>
              <td>302.8Mo</td>
              <td><span class="seed_ok">1882</span></td>
              <td>139</td>
            </tr>
          </tbody>
        </table>
        """
        let rows = Torrent9Provider.parseSearchRows(html: html, scope: .series)
        #expect(rows.count == 1)
        #expect(rows[0].title == "Dune: Prophecy S01E05 FRENCH HDTV 2024")
        #expect(rows[0].seeders == 1882)
        #expect(rows[0].leechers == 139)
        #expect(rows[0].sizeBytes > 300_000_000)

        let movieRows = Torrent9Provider.parseSearchRows(html: html, scope: .movies)
        #expect(movieRows.isEmpty)

        let detailHTML = #"<a class="btn" href="magnet:?xt=urn:btih:6ff64f279ae49edb2484f5201cfad2a54df6691d&tr=udp://tracker.opentrackr.org:1337/announce">Magnet</a>"#
        let magnet = Torrent9Provider.extractMagnetLink(from: detailHTML)
        #expect(magnet?.hasPrefix("magnet:?xt=urn:btih:6ff64f279ae49edb2484f5201cfad2a54df6691d") == true)
    }

    @Test("TransmissionRPCClient parses torrent-get payload")
    func testTransmissionParse() {
        let dict: [String: Any] = [
            "id": 7,
            "name": "Ubuntu 24.04",
            "hashString": "0123456789abcdef0123456789abcdef01234567",
            "status": 4,
            "percentDone": 0.42,
            "totalSize": 5_000_000_000,
            "rateDownload": 1_250_000,
            "rateUpload": 50_000,
            "eta": 120,
            "peersConnected": 18,
            "downloadDir": "/Users/demo/Downloads",
            "errorString": ""
        ]
        let parsed = TransmissionRPCClient.parseTorrent(dict)
        #expect(parsed != nil)
        #expect(parsed?.id == 7)
        #expect(parsed?.status == .download)
        #expect(parsed?.status.isActive == true)
        #expect(parsed?.percentDone == 0.42)
        #expect(parsed?.rateDownload == 1_250_000)
    }

    @Test("EpubConverter splits chapters and creates valid EPUB 3.0 from TXT")
    func testEpubConverterFromText() async throws {
        let fm = FileManager.default
        let tmpDir = fm.temporaryDirectory.appendingPathComponent("epub-test-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmpDir) }

        let txtURL = tmpDir.appendingPathComponent("mon_roman.txt")
        let epubURL = tmpDir.appendingPathComponent("mon_roman.epub")
        let content = """
        # Chapitre 1

        Il faisait beau ce matin-là.

        # Chapitre 2

        L'aventure continue sur liseuse.
        """
        try content.write(to: txtURL, atomically: true, encoding: .utf8)

        let result = try await EpubConverter.convert(
            inputURL: txtURL,
            outputURL: epubURL,
            options: EpubConversionOptions(title: "Mon Roman", author: "Auteur Test", language: "fr")
        )
        #expect(result.resolvedMode == .bookReflowable)
        #expect(result.pageOrChapterCount == 2)
        #expect(result.outputSizeBytes > 0)
        #expect(fm.fileExists(atPath: epubURL.path))
    }

    @Test("PortalSource and Torrent9 browse URLs route categories correctly")
    func testPortalBrowseRouting() {
        #expect(PortalSource.yts.supportedScopes == [.all, .movies])
        #expect(PortalSource.nyaa.supportedScopes == [.all, .books])
        #expect(PortalSource.knaben.supportedScopes.count == SearchScope.allCases.count)

        let t9Movies = Torrent9Provider.buildSearchURL(baseURL: "https://www7.torrent9.to", query: "", scope: .movies)
        #expect(t9Movies?.absoluteString == "https://www7.torrent9.to/torrents_films.html")

        let t9Series = Torrent9Provider.buildSearchURL(baseURL: "https://www7.torrent9.to", query: "", scope: .series)
        #expect(t9Series?.absoluteString == "https://www7.torrent9.to/torrents_series.html")

        let t9Docs = Torrent9Provider.buildSearchURL(baseURL: "https://www7.torrent9.to", query: "", scope: .documentaries)
        #expect(t9Docs?.absoluteString == "https://www7.torrent9.to/search_torrent/documentaire.html,trie-seeds-d")

        let t9TV = Torrent9Provider.buildSearchURL(baseURL: "https://www7.torrent9.to", query: "", scope: .tvShows, page: 2)
        #expect(t9TV?.absoluteString == "https://www7.torrent9.to/search_torrent/emission.html,trie-seeds-d,page-2")

        let t9Books = Torrent9Provider.buildSearchURL(baseURL: "https://www7.torrent9.to", query: "", scope: .books)
        #expect(t9Books?.absoluteString == "https://www7.torrent9.to/torrents_ebook.html")
    }

    @Test("TrailerService cleans release titles and detects movies")
    func testTrailerServiceTitleAndDetection() {
        #expect(TrailerService.cleanMovieTitle(from: "The.Mosquito.Bowl.2026.MULTi.AD.1080p.WEB.x264") == "The Mosquito Bowl 2026")
        #expect(TrailerService.cleanMovieTitle(from: "Dune.Part.Two.2024.TRUEFRENCH.2160p.HDR.HEVC") == "Dune Part Two 2024")

        let movie = TorrentResult(
            title: "Way.of.the.Warrior.Kid.2026.MULTI.VFF.1080p",
            infoHash: "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
            magnet: "magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
            sizeBytes: 5_000_000_000,
            seeders: 10,
            leechers: 1,
            source: "torrent9",
            tags: ["1080p", "FR"]
        )
        #expect(TrailerService.isLikelyMovie(movie, scope: .movies) == true)
        #expect(TrailerService.isLikelyMovie(movie, scope: .books) == false)

        let book = TorrentResult(
            title: "Gaston Lagaffe [CBZ]",
            infoHash: "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
            magnet: "magnet:?xt=urn:btih:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
            sizeBytes: 50_000_000,
            seeders: 10,
            leechers: 1,
            source: "knaben",
            tags: ["CBZ"]
        )
        #expect(TrailerService.isLikelyMovie(book, scope: .all) == false)
    }

    @Test("MkvConverter builds fast remux and compatible MP4 ffmpeg arguments")
    func testMkvConverterArguments() {
        let input = URL(fileURLWithPath: "/tmp/film.mkv")
        let output = URL(fileURLWithPath: "/tmp/film.mp4")
        let probe = MkvProbeInfo(
            durationSeconds: 120.0,
            streams: [
                .init(index: 0, codecType: "video", codecName: "h264"),
                .init(index: 1, codecType: "audio", codecName: "aac"),
                .init(index: 2, codecType: "subtitle", codecName: "subrip"),
                .init(index: 3, codecType: "subtitle", codecName: "hdmv_pgs_subtitle")
            ]
        )

        let fastArgs = MkvConverter.buildFFmpegArguments(
            inputURL: input,
            outputURL: output,
            mode: .fast,
            subtitleMode: .convertText,
            probe: probe
        )
        #expect(fastArgs.contains("-c:v"))
        #expect(fastArgs.contains("copy"))
        #expect(fastArgs.contains("0:2"))
        #expect(!fastArgs.contains("0:3"))
        #expect(fastArgs.contains("mov_text"))

        let compatArgs = MkvConverter.buildFFmpegArguments(
            inputURL: input,
            outputURL: output,
            mode: .compatible,
            subtitleMode: .none,
            probe: probe
        )
        #expect(compatArgs.contains("-c:a"))
        #expect(compatArgs.contains("aac"))
        #expect(compatArgs.contains("-ac"))
        #expect(compatArgs.contains("-sn"))
    }

    @Test("VersionCompare orders release tags")
    func testVersionCompare() {
        #expect(VersionCompare.isNewer("v1.0.1", than: "1.0.0"))
        #expect(VersionCompare.isNewer("1.10", than: "1.9.9"))
        #expect(!VersionCompare.isNewer("v1.0.0", than: "1.0.0"))
        #expect(!VersionCompare.isNewer("1.0", than: "1.0.0"))
        #expect(!VersionCompare.isNewer("0.9.9", than: "1.0.0"))
    }
}

@Test func coreTextsExistInFourLanguages() {
    for key in ["err.url", "progress.done", "book.toc", "epub.calibre"] {
        let values = ["fr", "en", "it", "es"].map { CoreL10n.t(key, lang: $0, "x") }
        #expect(!values.contains(key))
    }
    #expect(CoreL10n.t("book.page", lang: "es", 3) == "Página 3")
}

@Test func androidSectionKeepsOnlyAndroidPackages() throws {
    #expect(AndroidFilter.matches("Game_v1 (apk+obb)"))
    #expect(AndroidFilter.matches("Foo_Android_2.0"))
    #expect(!AndroidFilter.matches("APKH-200 video"))
    let csv = #"{"torrents":[{"infohash":"b49010294e6c6ab8a6d7213b33d3a8dafc5d761a","name":"App APK","size_bytes":10,"seeders":3,"leechers":1}]}"#
    #expect(try TorrentCSVProvider.decode(Data(csv.utf8)).first?.seeders == 3)
    let feed = "<rss><channel><item><title>X apk</title><size>5</size><seeders>2</seeders><info_hash>88fe3e5c41fed443045b987e25fdc7dd264c6e4d</info_hash></item></channel></rss>"
    #expect(try TorrentDownloadsProvider.decode(Data(feed.utf8)).first?.sizeBytes == 5)
}
@Test func watchedSeriesReportsEachNewEpisodeOnce() {
    func item(_ title: String, _ hash: String, _ seeders: Int) -> TorrentResult {
        TorrentResult(title: title, infoHash: hash, magnet: "magnet:?xt=urn:btih:\(hash)", sizeBytes: 1, seeders: seeders, leechers: 0, source: "t")
    }
    #expect(WatchMatcher.episodeKey("Show.S02E05.1080p") == "s02e05")
    #expect(WatchMatcher.episodeKey("Show 2x05 720p") == "s02e05")
    #expect(WatchMatcher.episodeKey("Movie 1920x1080") == nil)
    var watch = SavedWatch(query: "my show", scope: .series, languages: [], quality: "Tous")
    watch.seen = ["s01e01"]
    let found = WatchMatcher.newItems([
        item("My.Show.S01E01", "a", 9), item("My.Show.S01E02.720p", "b", 3), item("My.Show.S01E02.1080p", "c", 8),
        item("My.Show.Season.1", "d", 50), item("Other.S01E03", "e", 5), item("My.Show.S01E04", "f", 0)
    ], watch: watch)
    #expect(found.map(\.key) == ["s01e02"])
    #expect(found.first?.result.infoHash == "c")
}

@Test func transmissionFilesAreParsed() async {
    let payload: [String: Any] = ["arguments": ["torrents": [["files": [["name": "a.mkv", "length": 10], ["name": "s.mkv", "length": 1]], "wanted": [1, 0]]]]]
    let files = TransmissionRPCClient.parseFiles(payload)
    #expect(files.map(\.wanted) == [true, false])
    #expect(files.first?.length == 10)
}

@Test func subtitleQueryHashAndNames() throws {
    let episode = SubtitleService.query(for: "Show/My.Show.S02E05.1080p.WEB.mkv")
    #expect(episode.title.lowercased() == "my show")
    #expect(episode.season == 2 && episode.episode == 5)
    #expect(SubtitleService.query(for: "Sintel.2010.1080p.mkv").season == nil)
    #expect(SubtitleService.searchURL(["sublanguageid": "fre", "query": "My Show"])?.absoluteString
        == "https://rest.opensubtitles.org/search/query-my%20show/sublanguageid-fre")
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let video = folder.appendingPathComponent("film.mkv")
    try Data(count: 131_072).write(to: video)
    #expect(SubtitleService.hash(of: video)?.hash == "0000000000020000")
    let first = SubtitleService.destination(video: video, language: "fre", format: "srt")
    #expect(first.lastPathComponent == "film.fr.srt")
    try Data("x".utf8).write(to: first)
    #expect(SubtitleService.destination(video: video, language: "fre", format: "exe").lastPathComponent == "film.fr.2.srt")
    #expect(String(data: SubtitleService.utf8(Data([0xE9]), declared: "CP1252"), encoding: .utf8) == "é")
}

@Test(.enabled(if: ProcessInfo.processInfo.environment["MT_LIVE"] != nil)) func liveSubtitles() async throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    for name in ["Sintel.2010.1080p.mkv", "Breaking.Bad.S01E02.720p.mkv"] {
        let found = try await SubtitleService.search(fileName: name, file: nil, language: "fre")
        print("LIVE", name, found.count, found.first?.name ?? "-")
        if let first = found.first {
            let saved = try await SubtitleService.download(first, for: folder.appendingPathComponent(name))
            let text = try String(contentsOf: saved, encoding: .utf8)
            print("LIVE saved", saved.lastPathComponent, text.count, text.contains("-->"))
        }
    }
}

@Test func oxTorrentParsesRowsAndMagnet() {
    let html = """
    <table><tbody><tr>
    <td width="71%"><i class="Ebook"></i>  <a href="/torrent/59380/alcolix-bdfr-pdf" title="Alcolix - BDFR.pdf en Torrent">Alcolix</a></td>
    <td>8.2 MB</td><td><img alt="seeders">7</td><td><img alt="leechers">2</td></tr></tbody></table>
    """
    let rows = OxTorrentProvider.parseRows(html)
    #expect(rows.count == 1)
    #expect(rows[0].title == "Alcolix - BDFR.pdf")
    #expect(rows[0].path == "/torrent/59380/alcolix-bdfr-pdf")
    #expect(rows[0].seeders == 7 && rows[0].leechers == 2)
    #expect(OxTorrentProvider.searchURL(base: "https://x.co", query: "tintin lotus")?.absoluteString == "https://x.co/recherche/ebook/tintin%20lotus")
    #expect(OxTorrentProvider.magnet(in: #"<a href="magnet:?xt=urn:btih:fb2eeb941b644e416f77f4f5af5559a5670f41b9&amp;tr=u">"#)?.contains("&tr=u") == true)
}

@Test(.enabled(if: ProcessInfo.processInfo.environment["MT_LIVE"] != nil)) func liveOxTorrent() async throws {
    let found = try await OxTorrentProvider().search(query: "asterix", scope: .books)
    print("LIVE oxtorrent", found.count, found.first?.title ?? "-")
    #expect(!found.isEmpty)
}

@Test func androidPortalsDecode() {
    let hash = "D59C998A5A176BBE551A23D6E9C42BBB91FA0511"
    let lime = LimeTorrentsProvider.decode("<item><title>Reader Apk</title><size>39116573</size><description>Seeds: 3 , Leechers 1</description><enclosure url=\"https://itorrents.net/torrent/\(hash).torrent?title=x\" /></item>")
    #expect(lime.first?.seeders == 3 && lime.first?.sizeBytes == 39116573)
    let bt = BT4GProvider.decode("<item><title>app apk</title><link>magnet:?xt=urn:btih:\(hash)&amp;dn=x</link><description><![CDATA[app<br>203.94MB<br>Application]]></description></item>")
    #expect(bt.first?.sizeBytes ?? 0 > 200_000_000)
    let rutor = RutorProvider.decode("<tr class=\"gai\"><td><a href=\"magnet:?xt=urn:btih:\(hash)&dn=r\">M</a><a href=\"/torrent/7/mx-android\">MX Android </a></td> <td align=\"right\">71.06&nbsp;MB</td><td><span class=\"green\"><img alt=\"S\" />&nbsp;4</span> <span class=\"red\">&nbsp;2</span></td></tr>")
    #expect(rutor.first?.title == "MX Android")
    #expect(rutor.first?.seeders == 4 && rutor.first?.leechers == 2)
    #expect(rutor.first?.sizeBytes ?? 0 > 70_000_000)
}

@Test(.enabled(if: ProcessInfo.processInfo.environment["MT_LIVE"] != nil)) func liveAndroidPortals() async throws {
    for provider in [LimeTorrentsProvider(), BT4GProvider(), RutorProvider()] as [any TorrentProvider] {
        let found = try await provider.search(query: "player", scope: .android)
        print("LIVE", provider.name, found.count, found.first?.title ?? "-", found.first?.seeders ?? 0)
        #expect(!found.isEmpty)
    }
}
