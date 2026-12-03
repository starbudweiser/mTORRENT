import AppKit
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

/// Conversion layout strategy for the target e-reader EPUB.
public enum EpubConversionMode: String, CaseIterable, Identifiable, Sendable {
    case auto = "Automatique"
    case comicFixedLayout = "BD / Manga (Pages fixes)"
    case bookReflowable = "Livre (Texte fluide)"

    public var id: String { rawValue }
}

/// Configuration options for EPUB 3.0 generation.
public struct EpubConversionOptions: Sendable {
    public var title: String
    public var author: String
    public var language: String
    public var mode: EpubConversionMode
    public var maxImageWidth: Int
    public var jpegQuality: Double
    public var grayscaleEInk: Bool
    public var pdfRenderDPI: CGFloat

    public init(
        title: String = "",
        author: String = "",
        language: String = "fr",
        mode: EpubConversionMode = .auto,
        maxImageWidth: Int = 1600,
        jpegQuality: Double = 0.86,
        grayscaleEInk: Bool = false,
        pdfRenderDPI: CGFloat = 180
    ) {
        self.title = title
        self.author = author
        self.language = language
        self.mode = mode
        self.maxImageWidth = maxImageWidth
        self.jpegQuality = jpegQuality
        self.grayscaleEInk = grayscaleEInk
        self.pdfRenderDPI = pdfRenderDPI
    }
}

public struct EpubConversionResult: Sendable {
    public let outputURL: URL
    public let pageOrChapterCount: Int
    public let outputSizeBytes: Int64
    public let resolvedMode: EpubConversionMode
    public let batchOutputURLs: [URL]

    public init(
        outputURL: URL,
        pageOrChapterCount: Int,
        outputSizeBytes: Int64,
        resolvedMode: EpubConversionMode,
        batchOutputURLs: [URL]? = nil
    ) {
        self.outputURL = outputURL
        self.pageOrChapterCount = pageOrChapterCount
        self.outputSizeBytes = outputSizeBytes
        self.resolvedMode = resolvedMode
        self.batchOutputURLs = batchOutputURLs ?? [outputURL]
    }
}

public enum EpubConversionError: Error, LocalizedError, Sendable {
    case unsupportedFormat(String)
    case archiveExtractionFailed(String)
    case noContentFound
    case zipPackagingFailed(String)
    case calibreRequired(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedFormat(let ext):
            return CoreL10n.t("epub.unsupported", ext)
        case .archiveExtractionFailed(let detail):
            return CoreL10n.t("epub.extraction", detail)
        case .noContentFound:
            return CoreL10n.t("epub.noContent")
        case .zipPackagingFailed(let detail):
            return CoreL10n.t("epub.packaging", detail)
        case .calibreRequired(let ext):
            return CoreL10n.t("epub.calibre", ext)
        }
    }
}

/// Converts comics (CBZ, CBR, CB7, CBT, image folders, scanned PDF) and books/documents
/// (PDF, TXT, MD, HTML, RTF, DOCX, DOC, FB2) into e-reader-ready EPUB 3.0 (+ NCX).
public enum EpubConverter {
    public static let supportedComicExtensions: Set<String> = ["cbz", "cbr", "cb7", "cbt"]
    public static let supportedDocumentExtensions: Set<String> = ["pdf", "txt", "md", "markdown", "html", "htm", "xhtml", "rtf", "docx", "doc", "fb2"]
    public static let calibreOnlyExtensions: Set<String> = ["mobi", "azw3", "azw", "djvu", "lit", "pdb"]
    public static let supportedImageExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "gif", "tif", "tiff", "bmp"]

    public static var allSupportedExtensions: [String] {
        Array(supportedComicExtensions.union(supportedDocumentExtensions).union(calibreOnlyExtensions).union(["epub"])).sorted()
    }

    public static var isKepubifyAvailable: Bool {
        locateKepubify() != nil
    }

    public static func convertToKepub(inputEPUB: URL, outputDirectory: URL? = nil) async throws -> URL {
        guard let tool = locateKepubify() else {
            throw EpubConversionError.unsupportedFormat(CoreL10n.t("kepubify.missing"))
        }
        return try await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            let tempOut = fm.temporaryDirectory.appendingPathComponent("mtorrent-kepub-\(UUID().uuidString)", isDirectory: true)
            try fm.createDirectory(at: tempOut, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: tempOut) }

            try runProcess(executable: tool, arguments: ["-o", tempOut.path, inputEPUB.path])
            guard let generated = (try? fm.contentsOfDirectory(at: tempOut, includingPropertiesForKeys: nil))?
                .first(where: { $0.lastPathComponent.hasSuffix(".kepub.epub") }) else {
                throw EpubConversionError.zipPackagingFailed(CoreL10n.t("kepubify.noOutput"))
            }

            let targetDir = outputDirectory ?? inputEPUB.deletingLastPathComponent()
            let baseName = inputEPUB.deletingPathExtension().lastPathComponent
            let finalURL = targetDir.appendingPathComponent("\(baseName).kepub.epub")
            if fm.fileExists(atPath: finalURL.path) {
                try fm.removeItem(at: finalURL)
            }
            try fm.copyItem(at: generated, to: finalURL)
            return finalURL
        }.value
    }

    public static func convert(
        inputURL: URL,
        outputURL: URL? = nil,
        options: EpubConversionOptions = EpubConversionOptions(),
        onProgress: (@Sendable (Double, String) -> Void)? = nil
    ) async throws -> EpubConversionResult {
        try await Task.detached(priority: .userInitiated) {
            try convertSync(inputURL: inputURL, outputURL: outputURL, options: options, onProgress: onProgress)
        }.value
    }

    private static func convertSync(
        inputURL: URL,
        outputURL: URL?,
        options: EpubConversionOptions,
        onProgress: (@Sendable (Double, String) -> Void)?
    ) throws -> EpubConversionResult {
        let fm = FileManager.default
        let ext = inputURL.pathExtension.lowercased()
        var isDirectory: ObjCBool = false
        _ = fm.fileExists(atPath: inputURL.path, isDirectory: &isDirectory)

        let rawTitle = options.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = rawTitle.isEmpty ? inputURL.deletingPathExtension().lastPathComponent : rawTitle
        let author = options.author.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? CoreL10n.t("book.unknown", lang: options.language) : options.author.trimmingCharacters(in: .whitespacesAndNewlines)
        let destination = outputURL ?? inputURL.deletingPathExtension().appendingPathExtension("epub")

        if isDirectory.boolValue {
            let batchFiles = collectConvertibleFiles(in: inputURL)
            if !batchFiles.isEmpty {
                let outDir = outputURL ?? inputURL.appendingPathComponent("EPUB", isDirectory: true)
                try fm.createDirectory(at: outDir, withIntermediateDirectories: true)

                var generatedURLs: [URL] = []
                var totalPages = 0
                var totalBytes: Int64 = 0
                var lastMode: EpubConversionMode = .comicFixedLayout
                let count = Double(batchFiles.count)

                for (idx, fileURL) in batchFiles.enumerated() {
                    let fileTitle = fileURL.deletingPathExtension().lastPathComponent
                    var fileOpts = options
                    fileOpts.title = fileTitle
                    let outFile = outDir.appendingPathComponent(fileTitle).appendingPathExtension("epub")

                    let res = try convertSync(
                        inputURL: fileURL,
                        outputURL: outFile,
                        options: fileOpts,
                        onProgress: { subProgress, status in
                            let overall = (Double(idx) + subProgress) / count
                            onProgress?(overall, "[\(idx + 1)/\(batchFiles.count)] \(fileURL.lastPathComponent) — \(status)")
                        }
                    )
                    generatedURLs.append(res.outputURL)
                    totalPages += res.pageOrChapterCount
                    totalBytes += res.outputSizeBytes
                    lastMode = res.resolvedMode
                }

                onProgress?(1.0, CoreL10n.t("progress.batch", generatedURLs.count))
                return EpubConversionResult(
                    outputURL: outDir,
                    pageOrChapterCount: totalPages,
                    outputSizeBytes: totalBytes,
                    resolvedMode: lastMode,
                    batchOutputURLs: generatedURLs
                )
            }
        }

        if calibreOnlyExtensions.contains(ext) {
            if let calibre = locateCalibreConvert() {
                onProgress?(0.2, CoreL10n.t("progress.calibre"))
                try runProcess(executable: calibre, arguments: [inputURL.path, destination.path])
                let size = (try? fm.attributesOfItem(atPath: destination.path)[.size] as? NSNumber)?.int64Value ?? 0
                onProgress?(1.0, CoreL10n.t("progress.done"))
                return EpubConversionResult(outputURL: destination, pageOrChapterCount: 1, outputSizeBytes: size, resolvedMode: .bookReflowable)
            }
            throw EpubConversionError.calibreRequired(ext)
        }

        let resolvedMode: EpubConversionMode
        if options.mode != .auto {
            resolvedMode = options.mode
        } else if isDirectory.boolValue || supportedComicExtensions.contains(ext) || supportedImageExtensions.contains(ext) {
            resolvedMode = .comicFixedLayout
        } else if ext == "pdf" {
            resolvedMode = detectPDFMode(at: inputURL)
        } else if supportedDocumentExtensions.contains(ext) {
            resolvedMode = .bookReflowable
        } else {
            throw EpubConversionError.unsupportedFormat(ext)
        }

        let workDir = fm.temporaryDirectory.appendingPathComponent("mtorrent-epub-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: workDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: workDir) }

        let epubRoot = workDir.appendingPathComponent("epub", isDirectory: true)
        let metaInf = epubRoot.appendingPathComponent("META-INF", isDirectory: true)
        let oebps = epubRoot.appendingPathComponent("OEBPS", isDirectory: true)
        let textDir = oebps.appendingPathComponent("text", isDirectory: true)
        let imagesDir = oebps.appendingPathComponent("images", isDirectory: true)
        let stylesDir = oebps.appendingPathComponent("styles", isDirectory: true)

        for dir in [metaInf, textDir, imagesDir, stylesDir] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }

        let count: Int
        switch resolvedMode {
        case .comicFixedLayout, .auto:
            count = try buildComicEPUB(
                inputURL: inputURL,
                isDirectory: isDirectory.boolValue,
                ext: ext,
                workDir: workDir,
                oebps: oebps,
                textDir: textDir,
                imagesDir: imagesDir,
                stylesDir: stylesDir,
                title: title,
                author: author,
                options: options,
                onProgress: onProgress
            )
        case .bookReflowable:
            count = try buildReflowableEPUB(
                inputURL: inputURL,
                ext: ext,
                oebps: oebps,
                textDir: textDir,
                stylesDir: stylesDir,
                title: title,
                author: author,
                options: options,
                onProgress: onProgress
            )
        }

        onProgress?(0.92, CoreL10n.t("progress.packaging"))
        try writeContainerXML(to: metaInf)
        try packageEPUB(epubRoot: epubRoot, destination: destination)

        let size = (try? fm.attributesOfItem(atPath: destination.path)[.size] as? NSNumber)?.int64Value ?? 0
        onProgress?(1.0, CoreL10n.t("progress.done"))
        return EpubConversionResult(
            outputURL: destination,
            pageOrChapterCount: count,
            outputSizeBytes: size,
            resolvedMode: resolvedMode
        )
    }

    // MARK: - Comic / BD Fixed-Layout Builder

    private struct ComicPageInfo {
        let index: Int
        let imageFilename: String
        let width: Int
        let height: Int
    }

    private static func buildComicEPUB(
        inputURL: URL,
        isDirectory: Bool,
        ext: String,
        workDir: URL,
        oebps: URL,
        textDir: URL,
        imagesDir: URL,
        stylesDir: URL,
        title: String,
        author: String,
        options: EpubConversionOptions,
        onProgress: (@Sendable (Double, String) -> Void)?
    ) throws -> Int {
        onProgress?(0.08, CoreL10n.t("progress.pages"))
        var pageFiles: [URL] = []

        if isDirectory {
            pageFiles = collectImageFiles(in: inputURL)
        } else if supportedImageExtensions.contains(ext) {
            pageFiles = [inputURL]
        } else if ext == "pdf" {
            let renderedDir = workDir.appendingPathComponent("pdf-pages", isDirectory: true)
            try FileManager.default.createDirectory(at: renderedDir, withIntermediateDirectories: true)
            pageFiles = try renderPDFPages(inputURL: inputURL, outputDir: renderedDir, dpi: options.pdfRenderDPI, onProgress: onProgress)
        } else if supportedComicExtensions.contains(ext) {
            let extractDir = workDir.appendingPathComponent("extracted", isDirectory: true)
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
            try extractArchive(inputURL: inputURL, to: extractDir, ext: ext)
            pageFiles = collectImageFiles(in: extractDir)
        } else {
            throw EpubConversionError.unsupportedFormat(ext)
        }

        guard !pageFiles.isEmpty else {
            throw EpubConversionError.noContentFound
        }

        var pages: [ComicPageInfo] = []
        pages.reserveCapacity(pageFiles.count)
        let total = Double(pageFiles.count)
        for (idx, srcURL) in pageFiles.enumerated() {
            let progress = 0.20 + (Double(idx) / total) * 0.65
            onProgress?(progress, CoreL10n.t("progress.optimize", idx + 1, pageFiles.count))

            autoreleasepool {
                let imageFilename = String(format: "page_%04d.jpg", idx + 1)
                let destURL = imagesDir.appendingPathComponent(imageFilename)
                if let dims = optimizeImageForEReader(
                    sourceURL: srcURL,
                    destinationURL: destURL,
                    maxWidth: options.maxImageWidth,
                    quality: options.jpegQuality,
                    grayscale: options.grayscaleEInk
                ) {
                    pages.append(ComicPageInfo(index: idx + 1, imageFilename: imageFilename, width: dims.width, height: dims.height))
                }
            }
        }

        guard !pages.isEmpty else {
            throw EpubConversionError.noContentFound
        }

        let css = """
        @page { margin: 0; padding: 0; }
        html, body { margin: 0; padding: 0; width: 100%; height: 100%; background-color: #ffffff; }
        body { display: flex; align-items: center; justify-content: center; overflow: hidden; }
        img { display: block; width: 100%; height: 100%; object-fit: contain; }
        """
        try css.write(to: stylesDir.appendingPathComponent("style.css"), atomically: true, encoding: .utf8)

        for page in pages {
            let pageHTML = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE html>
            <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="\(escapeXML(options.language))">
            <head>
              <meta charset="UTF-8" />
              <title>\(escapeXML(title)) — \(CoreL10n.t("book.page", lang: options.language, page.index))</title>
              <meta name="viewport" content="width=\(page.width), height=\(page.height)" />
              <link rel="stylesheet" type="text/css" href="../styles/style.css" />
            </head>
            <body>
              <img src="../images/\(page.imageFilename)" alt="\(CoreL10n.t("book.page", lang: options.language, page.index))" />
            </body>
            </html>
            """
            let filename = String(format: "page_%04d.xhtml", page.index)
            try pageHTML.write(to: textDir.appendingPathComponent(filename), atomically: true, encoding: .utf8)
        }

        let uuid = UUID().uuidString
        let navItems = pages.prefix(50).map { page in
            let filename = String(format: "text/page_%04d.xhtml", page.index)
            return #"<li><a href="\#(filename)">\#(CoreL10n.t("book.page", lang: options.language, page.index))</a></li>"#
        }.joined(separator: "\n        ")

        let navXHTML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE html>
        <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="\(escapeXML(options.language))">
        <head>
          <meta charset="UTF-8" />
          <title>\(CoreL10n.t("book.toc", lang: options.language))</title>
        </head>
        <body>
          <nav epub:type="toc" id="toc">
            <h1>\(escapeXML(title))</h1>
            <ol>
              \(navItems)
            </ol>
          </nav>
        </body>
        </html>
        """
        try navXHTML.write(to: oebps.appendingPathComponent("nav.xhtml"), atomically: true, encoding: .utf8)

        let ncxNavPoints = pages.prefix(50).map { page in
            let filename = String(format: "text/page_%04d.xhtml", page.index)
            return """
                <navPoint id="navPoint-\(page.index)" playOrder="\(page.index)">
                  <navLabel><text>\(CoreL10n.t("book.page", lang: options.language, page.index))</text></navLabel>
                  <content src="\(filename)" />
                </navPoint>
            """
        }.joined(separator: "\n")
        try writeNCX(to: oebps, uuid: uuid, title: title, navPoints: ncxNavPoints)

        var manifestItems = [
            #"<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav" />"#,
            #"<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml" />"#,
            #"<item id="css" href="styles/style.css" media-type="text/css" />"#
        ]
        var spineItems: [String] = []

        for page in pages {
            let imgID = String(format: "img_%04d", page.index)
            let pageID = String(format: "page_%04d", page.index)
            let coverAttr = page.index == 1 ? #" properties="cover-image""# : ""
            manifestItems.append(#"<item id="\#(imgID)" href="images/\#(page.imageFilename)" media-type="image/jpeg"\#(coverAttr) />"#)
            manifestItems.append(#"<item id="\#(pageID)" href="text/\#(pageID).xhtml" media-type="application/xhtml+xml" />"#)
            spineItems.append(#"<itemref idref="\#(pageID)" />"#)
        }

        let modified = iso8601Now()
        let opf = """
        <?xml version="1.0" encoding="UTF-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid" prefix="rendition: http://www.idpf.org/vocab/rendition/#">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:identifier id="bookid">urn:uuid:\(uuid)</dc:identifier>
            <dc:title>\(escapeXML(title))</dc:title>
            <dc:creator>\(escapeXML(author))</dc:creator>
            <dc:language>\(escapeXML(options.language))</dc:language>
            <meta property="dcterms:modified">\(modified)</meta>
            <meta property="rendition:layout">pre-paginated</meta>
            <meta property="rendition:orientation">auto</meta>
            <meta property="rendition:spread">auto</meta>
          </metadata>
          <manifest>
            \(manifestItems.joined(separator: "\n    "))
          </manifest>
          <spine toc="ncx">
            \(spineItems.joined(separator: "\n    "))
          </spine>
        </package>
        """
        try opf.write(to: oebps.appendingPathComponent("content.opf"), atomically: true, encoding: .utf8)

        return pages.count
    }

    // MARK: - Reflowable Book Builder

    struct BookChapter {
        let index: Int
        let title: String
        let paragraphs: [String]
    }

    private static func buildReflowableEPUB(
        inputURL: URL,
        ext: String,
        oebps: URL,
        textDir: URL,
        stylesDir: URL,
        title: String,
        author: String,
        options: EpubConversionOptions,
        onProgress: (@Sendable (Double, String) -> Void)?
    ) throws -> Int {
        onProgress?(0.15, CoreL10n.t("progress.text"))
        let chapters = try extractChapters(from: inputURL, ext: ext, fallbackTitle: title)
        guard !chapters.isEmpty else {
            throw EpubConversionError.noContentFound
        }

        let css = """
        body { font-family: Georgia, "Times New Roman", serif; line-height: 1.55; margin: 1.2em 1.4em; }
        h1, h2 { font-family: -apple-system, BlinkMacSystemFont, sans-serif; line-height: 1.25; margin-top: 1.2em; margin-bottom: 0.7em; }
        p { margin: 0 0 0.75em 0; text-align: justify; }
        """
        try css.write(to: stylesDir.appendingPathComponent("style.css"), atomically: true, encoding: .utf8)

        onProgress?(0.55, CoreL10n.t("progress.chapters"))
        for chapter in chapters {
            let bodyHTML = chapter.paragraphs.map { "<p>\(escapeXML($0))</p>" }.joined(separator: "\n  ")
            let chapterXHTML = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE html>
            <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="\(escapeXML(options.language))">
            <head>
              <meta charset="UTF-8" />
              <title>\(escapeXML(chapter.title))</title>
              <link rel="stylesheet" type="text/css" href="../styles/style.css" />
            </head>
            <body>
              <h1>\(escapeXML(chapter.title))</h1>
              \(bodyHTML)
            </body>
            </html>
            """
            let filename = String(format: "chapter_%03d.xhtml", chapter.index)
            try chapterXHTML.write(to: textDir.appendingPathComponent(filename), atomically: true, encoding: .utf8)
        }

        let uuid = UUID().uuidString
        let navItems = chapters.map { ch in
            let filename = String(format: "text/chapter_%03d.xhtml", ch.index)
            return #"<li><a href="\#(filename)">\#(escapeXML(ch.title))</a></li>"#
        }.joined(separator: "\n        ")

        let navXHTML = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE html>
        <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="\(escapeXML(options.language))">
        <head>
          <meta charset="UTF-8" />
          <title>\(CoreL10n.t("book.toc", lang: options.language))</title>
        </head>
        <body>
          <nav epub:type="toc" id="toc">
            <h1>\(CoreL10n.t("book.toc", lang: options.language))</h1>
            <ol>
              \(navItems)
            </ol>
          </nav>
        </body>
        </html>
        """
        try navXHTML.write(to: oebps.appendingPathComponent("nav.xhtml"), atomically: true, encoding: .utf8)

        let ncxNavPoints = chapters.map { ch in
            let filename = String(format: "text/chapter_%03d.xhtml", ch.index)
            return """
                <navPoint id="navPoint-\(ch.index)" playOrder="\(ch.index)">
                  <navLabel><text>\(escapeXML(ch.title))</text></navLabel>
                  <content src="\(filename)" />
                </navPoint>
            """
        }.joined(separator: "\n")
        try writeNCX(to: oebps, uuid: uuid, title: title, navPoints: ncxNavPoints)

        var manifestItems = [
            #"<item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav" />"#,
            #"<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml" />"#,
            #"<item id="css" href="styles/style.css" media-type="text/css" />"#
        ]
        var spineItems: [String] = []
        for ch in chapters {
            let chID = String(format: "chapter_%03d", ch.index)
            manifestItems.append(#"<item id="\#(chID)" href="text/\#(chID).xhtml" media-type="application/xhtml+xml" />"#)
            spineItems.append(#"<itemref idref="\#(chID)" />"#)
        }

        let modified = iso8601Now()
        let opf = """
        <?xml version="1.0" encoding="UTF-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:identifier id="bookid">urn:uuid:\(uuid)</dc:identifier>
            <dc:title>\(escapeXML(title))</dc:title>
            <dc:creator>\(escapeXML(author))</dc:creator>
            <dc:language>\(escapeXML(options.language))</dc:language>
            <meta property="dcterms:modified">\(modified)</meta>
          </metadata>
          <manifest>
            \(manifestItems.joined(separator: "\n    "))
          </manifest>
          <spine toc="ncx">
            \(spineItems.joined(separator: "\n    "))
          </spine>
        </package>
        """
        try opf.write(to: oebps.appendingPathComponent("content.opf"), atomically: true, encoding: .utf8)

        return chapters.count
    }

    // MARK: - Extractors & Image Optimization

    static func detectPDFMode(at url: URL) -> EpubConversionMode {
        guard let doc = PDFDocument(url: url), doc.pageCount > 0 else {
            return .comicFixedLayout
        }
        let sampleCount = min(5, doc.pageCount)
        var totalChars = 0
        for i in 0..<sampleCount {
            if let text = doc.page(at: i)?.string {
                totalChars += text.trimmingCharacters(in: .whitespacesAndNewlines).count
            }
        }
        // If average extractable text per page is < 120 chars, it's a scanned comic/manga PDF
        return (totalChars / sampleCount) < 120 ? .comicFixedLayout : .bookReflowable
    }

    static func extractChapters(from url: URL, ext: String, fallbackTitle: String) throws -> [BookChapter] {
        let rawText: String
        switch ext {
        case "pdf":
            guard let doc = PDFDocument(url: url), doc.pageCount > 0 else {
                throw EpubConversionError.noContentFound
            }
            var pagesText: [String] = []
            for i in 0..<doc.pageCount {
                if let pageText = doc.page(at: i)?.string?.trimmingCharacters(in: .whitespacesAndNewlines), !pageText.isEmpty {
                    pagesText.append(pageText)
                }
            }
            rawText = pagesText.joined(separator: "\n\n")
        case "rtf", "docx", "doc", "html", "htm", "xhtml":
            if let attr = try? NSAttributedString(url: url, options: [:], documentAttributes: nil) {
                rawText = attr.string
            } else {
                rawText = try readTextFile(at: url)
            }
        case "fb2":
            let xmlString = try readTextFile(at: url)
            rawText = xmlString
                .replacingOccurrences(of: #"(?is)<binary[^>]*>.*?</binary>"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"(?i)</(p|title|subtitle|v)>"#, with: "\n\n", options: .regularExpression)
                .replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
        default:
            rawText = try readTextFile(at: url)
        }

        return splitIntoChapters(rawText: rawText, fallbackTitle: fallbackTitle)
    }

    static func splitIntoChapters(rawText: String, fallbackTitle: String) -> [BookChapter] {
        let normalized = rawText.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let blocks = normalized
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !blocks.isEmpty else { return [] }

        var chapters: [BookChapter] = []
        var currentTitle = fallbackTitle
        var currentParagraphs: [String] = []

        for block in blocks {
            let isHeading = block.hasPrefix("# ")
                || block.hasPrefix("## ")
                || block.range(of: #"^(?i)(chapitre|chapter|partie|part|prologue|épilogue|epilogue)\b[^\n]{0,60}$"#, options: .regularExpression) != nil

            if isHeading && !currentParagraphs.isEmpty {
                chapters.append(BookChapter(index: chapters.count + 1, title: currentTitle, paragraphs: currentParagraphs))
                currentTitle = block.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
                currentParagraphs = []
            } else if isHeading && currentParagraphs.isEmpty && chapters.isEmpty {
                currentTitle = block.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
            } else {
                let cleanParagraph = block.replacingOccurrences(of: #"\s*\n\s*"#, with: " ", options: .regularExpression)
                currentParagraphs.append(cleanParagraph)
            }
        }

        if !currentParagraphs.isEmpty {
            chapters.append(BookChapter(index: chapters.count + 1, title: currentTitle, paragraphs: currentParagraphs))
        }

        // If a long book has no explicit chapter markers, chunk into ~35-paragraph readable sections for e-readers
        if chapters.count == 1 && chapters[0].paragraphs.count > 50 {
            let allParas = chapters[0].paragraphs
            var chunked: [BookChapter] = []
            var idx = 0
            var part = 1
            while idx < allParas.count {
                let end = min(idx + 35, allParas.count)
                let slice = Array(allParas[idx..<end])
                let sectionTitle = part == 1 ? fallbackTitle : "\(fallbackTitle) (\(part))"
                chunked.append(BookChapter(index: part, title: sectionTitle, paragraphs: slice))
                idx = end
                part += 1
            }
            return chunked
        }

        return chapters
    }

    private static func readTextFile(at url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        if let latin1 = String(data: data, encoding: .isoLatin1) { return latin1 }
        throw EpubConversionError.noContentFound
    }

    private static func renderPDFPages(
        inputURL: URL,
        outputDir: URL,
        dpi: CGFloat,
        onProgress: (@Sendable (Double, String) -> Void)?
    ) throws -> [URL] {
        guard let doc = PDFDocument(url: inputURL), doc.pageCount > 0 else {
            throw EpubConversionError.noContentFound
        }
        var urls: [URL] = []
        let scale = dpi / 72.0
        for i in 0..<doc.pageCount {
            autoreleasepool {
                guard let page = doc.page(at: i) else { return }
                let bounds = page.bounds(for: .mediaBox)
                let width = max(1, Int(bounds.width * scale))
                let height = max(1, Int(bounds.height * scale))
                guard let rep = NSBitmapImageRep(
                    bitmapDataPlanes: nil,
                    pixelsWide: width,
                    pixelsHigh: height,
                    bitsPerSample: 8,
                    samplesPerPixel: 4,
                    hasAlpha: true,
                    isPlanar: false,
                    colorSpaceName: .deviceRGB,
                    bytesPerRow: 0,
                    bitsPerPixel: 0
                ) else { return }

                NSGraphicsContext.saveGraphicsState()
                if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
                    NSGraphicsContext.current = ctx
                    NSColor.white.setFill()
                    NSRect(x: 0, y: 0, width: width, height: height).fill()
                    ctx.cgContext.scaleBy(x: scale, y: scale)
                    page.draw(with: .mediaBox, to: ctx.cgContext)
                }
                NSGraphicsContext.restoreGraphicsState()

                if let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.90]) {
                    let outURL = outputDir.appendingPathComponent(String(format: "pdf_%04d.jpg", i + 1))
                    if (try? jpeg.write(to: outURL)) != nil {
                        urls.append(outURL)
                    }
                }
            }
            if i % 5 == 0 {
                onProgress?(0.10 + (Double(i) / Double(doc.pageCount)) * 0.12, CoreL10n.t("progress.pdf", i + 1, doc.pageCount))
            }
        }
        return urls
    }

    private static func extractArchive(inputURL: URL, to destination: URL, ext: String) throws {
        if ext == "cbz" || ext == "zip" {
            if FileManager.default.isExecutableFile(atPath: "/usr/bin/unzip") {
                try runProcess(executable: "/usr/bin/unzip", arguments: ["-qq", "-o", inputURL.path, "-d", destination.path])
                return
            }
        }
        if let sevenZip = locateSevenZip() {
            try runProcess(executable: sevenZip, arguments: ["x", "-y", "-o\(destination.path)", inputURL.path])
            return
        }
        if ext == "cbt", FileManager.default.isExecutableFile(atPath: "/usr/bin/tar") {
            try runProcess(executable: "/usr/bin/tar", arguments: ["-xf", inputURL.path, "-C", destination.path])
            return
        }
        throw EpubConversionError.archiveExtractionFailed(CoreL10n.t("tool.missing", ext))
    }

    private static func collectImageFiles(in directory: URL) -> [URL] {
        let fm = FileManager.default
        let rootPath = directory.standardizedFileURL.path + "/"
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var files: [URL] = []
        for case let fileURL as URL in enumerator {
            if fileURL.path.contains("__MACOSX") { continue }
            let rv = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            if rv?.isSymbolicLink == true || rv?.isRegularFile != true { continue }
            guard fileURL.standardizedFileURL.path.hasPrefix(rootPath) else { continue }
            let ext = fileURL.pathExtension.lowercased()
            if supportedImageExtensions.contains(ext) {
                files.append(fileURL)
            }
        }
        return files.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }

    private static func collectConvertibleFiles(in directory: URL) -> [URL] {
        let fm = FileManager.default
        let rootPath = directory.standardizedFileURL.path + "/"
        guard let enumerator = fm.enumerator(
            at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let allowed = supportedComicExtensions.union(supportedDocumentExtensions)
        var files: [URL] = []
        for case let fileURL as URL in enumerator {
            if fileURL.path.contains("__MACOSX") { continue }
            if fileURL.deletingLastPathComponent().lastPathComponent == "EPUB" { continue }
            let rv = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            if rv?.isSymbolicLink == true || rv?.isRegularFile != true { continue }
            guard fileURL.standardizedFileURL.path.hasPrefix(rootPath) else { continue }
            let ext = fileURL.pathExtension.lowercased()
            if allowed.contains(ext) {
                files.append(fileURL)
            }
        }
        return files.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }

    private static func optimizeImageForEReader(
        sourceURL: URL,
        destinationURL: URL,
        maxWidth: Int,
        quality: Double,
        grayscale: Bool
    ) -> (width: Int, height: Int)? {
        guard let src = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            return nil
        }

        let origW = cgImage.width
        let origH = cgImage.height
        guard origW > 0, origH > 0 else { return nil }

        let targetW: Int
        let targetH: Int
        if origW > maxWidth {
            let ratio = Double(maxWidth) / Double(origW)
            targetW = maxWidth
            targetH = max(1, Int(Double(origH) * ratio))
        } else {
            targetW = origW
            targetH = origH
        }

        let colorSpace = grayscale ? CGColorSpaceCreateDeviceGray() : (cgImage.colorSpace ?? CGColorSpaceCreateDeviceRGB())
        let bitmapInfo: UInt32 = grayscale ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue

        guard let ctx = CGContext(
            data: nil,
            width: targetW,
            height: targetH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        ctx.interpolationQuality = .high
        if !grayscale {
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: targetW, height: targetH))
        }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))

        guard let outputCG = ctx.makeImage(),
              let dest = CGImageDestinationCreateWithURL(destinationURL as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        let props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(dest, outputCG, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return (targetW, targetH)
    }

    // MARK: - EPUB Packaging Helpers

    private static func writeContainerXML(to metaInf: URL) throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml" />
          </rootfiles>
        </container>
        """
        try xml.write(to: metaInf.appendingPathComponent("container.xml"), atomically: true, encoding: .utf8)
    }

    private static func writeNCX(to oebps: URL, uuid: String, title: String, navPoints: String) throws {
        let ncx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
          <head>
            <meta name="dtb:uid" content="urn:uuid:\(uuid)" />
            <meta name="dtb:depth" content="1" />
            <meta name="dtb:totalPageCount" content="0" />
            <meta name="dtb:maxPageNumber" content="0" />
          </head>
          <docTitle><text>\(escapeXML(title))</text></docTitle>
          <navMap>
            \(navPoints)
          </navMap>
        </ncx>
        """
        try ncx.write(to: oebps.appendingPathComponent("toc.ncx"), atomically: true, encoding: .utf8)
    }

    private static func packageEPUB(epubRoot: URL, destination: URL) throws {
        let fm = FileManager.default
        let mimetypeURL = epubRoot.appendingPathComponent("mimetype")
        try "application/epub+zip".write(to: mimetypeURL, atomically: true, encoding: .ascii)

        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }

        // Standard EPUB requires `mimetype` first and uncompressed (-0 -X)
        try runProcess(
            executable: "/usr/bin/zip",
            arguments: ["-0", "-X", destination.path, "mimetype"],
            workingDirectory: epubRoot
        )
        try runProcess(
            executable: "/usr/bin/zip",
            arguments: ["-r", "-X", destination.path, "META-INF", "OEBPS"],
            workingDirectory: epubRoot
        )
    }

    private static func runProcess(executable: String, arguments: [String], workingDirectory: URL? = nil) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        if let workingDirectory {
            process.currentDirectoryURL = workingDirectory
        }
        let errPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errPipe
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errMsg = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "code \(process.terminationStatus)"
            throw EpubConversionError.zipPackagingFailed(errMsg)
        }
    }

    private static func locateSevenZip() -> String? {
        for path in ["/opt/homebrew/bin/7zz", "/opt/homebrew/bin/7z", "/usr/local/bin/7zz", "/usr/local/bin/7z"] {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    private static func locateCalibreConvert() -> String? {
        for path in ["/Applications/calibre.app/Contents/MacOS/ebook-convert", "/opt/homebrew/bin/ebook-convert", "/usr/local/bin/ebook-convert"] {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    public static func locateKepubify() -> String? {
        let candidates = [
            Bundle.main.resourcePath.map { $0 + "/kepubify" },
            "/opt/homebrew/bin/kepubify",
            "/usr/local/bin/kepubify"
        ].compactMap { $0 }
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private static func iso8601Now() -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: Date())
    }

    private static func escapeXML(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }
}
