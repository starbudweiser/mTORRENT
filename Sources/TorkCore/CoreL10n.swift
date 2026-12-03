import Foundation

/// Textes du cœur (erreurs, progression, contenu des livres générés) dans les 4 langues.
public enum CoreL10n {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var current = String(Locale.preferredLanguages.first?.prefix(2) ?? "en")

    /// Code de langue choisi dans l'appli.
    public static var language: String {
        get { lock.withLock { current } }
        set { lock.withLock { current = newValue } }
    }

    public static func t(_ key: String, lang: String? = nil, _ args: CVarArg...) -> String {
        guard let entry = table[key] else { return key }
        let format = entry[String((lang ?? language).prefix(2))] ?? entry["en"] ?? key
        return args.isEmpty ? format : String(format: format, arguments: args)
    }

    static let table: [String: [String: String]] = [
        "err.url": ["fr": "URL de requête invalide", "en": "Invalid request URL", "it": "URL della richiesta non valido", "es": "URL de solicitud no válida"],
        "err.blocked": ["fr": "Bloqué par une protection anti-robot", "en": "Blocked by anti-bot challenge", "it": "Bloccato da una protezione anti-bot", "es": "Bloqueado por una protección antibots"],
        "err.format": ["fr": "Format de réponse invalide : %@", "en": "Invalid response format: %@", "it": "Formato di risposta non valido: %@", "es": "Formato de respuesta no válido: %@"],
        "err.mirrors": ["fr": "Tous les miroirs ont échoué (%@)", "en": "All mirrors failed (%@)", "it": "Tutti i mirror hanno fallito (%@)", "es": "Fallaron todos los espejos (%@)"],
        "err.nonHTTP": ["fr": "réponse non HTTP", "en": "non-HTTP response", "it": "risposta non HTTP", "es": "respuesta no HTTP"],
        "err.xml": ["fr": "erreur d'analyse XML", "en": "XML parse error", "it": "errore di analisi XML", "es": "error al analizar el XML"],
        "err.torrent9.decode": ["fr": "page Torrent9 illisible", "en": "unable to decode Torrent9 HTML", "it": "pagina Torrent9 illeggibile", "es": "página de Torrent9 ilegible"],
        "err.torrent9.mirror": ["fr": "miroir Torrent9 inactif", "en": "not an active Torrent9 mirror", "it": "mirror Torrent9 non attivo", "es": "espejo de Torrent9 inactivo"],
        "rpc.endpoint": ["fr": "Adresse RPC Transmission invalide", "en": "Invalid Transmission RPC address", "it": "Indirizzo RPC Transmission non valido", "es": "Dirección RPC de Transmission no válida"],
        "rpc.http": ["fr": "Erreur HTTP Transmission (%d)", "en": "Transmission HTTP error (%d)", "it": "Errore HTTP Transmission (%d)", "es": "Error HTTP de Transmission (%d)"],
        "rpc.response": ["fr": "Réponse RPC Transmission invalide", "en": "Invalid Transmission RPC response", "it": "Risposta RPC Transmission non valida", "es": "Respuesta RPC de Transmission no válida"],
        "rpc.unknown": ["fr": "échec inconnu", "en": "unknown failure", "it": "errore sconosciuto", "es": "error desconocido"],
        "ffmpeg.missing": ["fr": "ffmpeg introuvable. Installez-le via Homebrew (brew install ffmpeg).", "en": "ffmpeg not found. Install it with Homebrew (brew install ffmpeg).", "it": "ffmpeg non trovato. Installalo con Homebrew (brew install ffmpeg).", "es": "No se encuentra ffmpeg. Instálalo con Homebrew (brew install ffmpeg)."],
        "ffmpeg.input": ["fr": "Fichier introuvable : %@", "en": "File not found: %@", "it": "File non trovato: %@", "es": "Archivo no encontrado: %@"],
        "ffmpeg.failed": ["fr": "Échec ffmpeg (code %d). %@", "en": "ffmpeg failed (code %d). %@", "it": "ffmpeg non riuscito (codice %d). %@", "es": "Error de ffmpeg (código %d). %@"],
        "ffmpeg.cancelled": ["fr": "Conversion annulée.", "en": "Conversion cancelled.", "it": "Conversione annullata.", "es": "Conversión cancelada."],
        "epub.unsupported": ["fr": "Format non pris en charge : .%@", "en": "Unsupported format: .%@", "it": "Formato non supportato: .%@", "es": "Formato no compatible: .%@"],
        "epub.extraction": ["fr": "Échec d'extraction de l'archive : %@", "en": "Archive extraction failed: %@", "it": "Estrazione dell'archivio non riuscita: %@", "es": "Error al extraer el archivo: %@"],
        "epub.noContent": ["fr": "Aucune page image ni texte exploitable trouvé dans le fichier.", "en": "No usable image page or text found in the file.", "it": "Nessuna pagina immagine o testo utilizzabile nel file.", "es": "No se encontró ninguna página de imagen ni texto utilizable."],
        "epub.packaging": ["fr": "Impossible de créer l'archive EPUB : %@", "en": "Could not create the EPUB archive: %@", "it": "Impossibile creare l'archivio EPUB: %@", "es": "No se pudo crear el archivo EPUB: %@"],
        "epub.calibre": ["fr": "Le format .%@ nécessite Calibre (ebook-convert) pour être converti.", "en": "Converting .%@ requires Calibre (ebook-convert).", "it": "Per convertire il formato .%@ serve Calibre (ebook-convert).", "es": "Para convertir el formato .%@ se necesita Calibre (ebook-convert)."],
        "kepubify.missing": ["fr": "kepubify introuvable", "en": "kepubify not found", "it": "kepubify non trovato", "es": "no se encuentra kepubify"],
        "kepubify.noOutput": ["fr": "Fichier .kepub.epub non généré par kepubify", "en": "kepubify did not produce a .kepub.epub file", "it": "kepubify non ha generato il file .kepub.epub", "es": "kepubify no generó el archivo .kepub.epub"],
        "tool.missing": ["fr": "Outil d'extraction manquant pour .%@", "en": "Missing extraction tool for .%@", "it": "Manca lo strumento di estrazione per .%@", "es": "Falta la herramienta de extracción para .%@"],
        "progress.batch": ["fr": "Conversion terminée (%d fichiers)", "en": "Conversion complete (%d files)", "it": "Conversione completata (%d file)", "es": "Conversión terminada (%d archivos)"],
        "progress.calibre": ["fr": "Conversion via Calibre…", "en": "Converting with Calibre…", "it": "Conversione con Calibre…", "es": "Convirtiendo con Calibre…"],
        "progress.done": ["fr": "Conversion terminée", "en": "Conversion complete", "it": "Conversione completata", "es": "Conversión terminada"],
        "progress.packaging": ["fr": "Empaquetage EPUB 3.0…", "en": "Packaging EPUB 3.0…", "it": "Creazione del pacchetto EPUB 3.0…", "es": "Empaquetando EPUB 3.0…"],
        "progress.pages": ["fr": "Extraction des pages…", "en": "Extracting pages…", "it": "Estrazione delle pagine…", "es": "Extrayendo páginas…"],
        "progress.optimize": ["fr": "Optimisation page %d/%d…", "en": "Optimizing page %d/%d…", "it": "Ottimizzazione pagina %d/%d…", "es": "Optimizando página %d/%d…"],
        "progress.text": ["fr": "Extraction du texte…", "en": "Extracting text…", "it": "Estrazione del testo…", "es": "Extrayendo texto…"],
        "progress.chapters": ["fr": "Génération des chapitres…", "en": "Building chapters…", "it": "Creazione dei capitoli…", "es": "Generando capítulos…"],
        "progress.pdf": ["fr": "Rendu PDF %d/%d…", "en": "Rendering PDF %d/%d…", "it": "Rendering PDF %d/%d…", "es": "Renderizando PDF %d/%d…"],
        "book.toc": ["fr": "Table des matières", "en": "Table of Contents", "it": "Indice", "es": "Índice"],
        "book.page": ["fr": "Page %d", "en": "Page %d", "it": "Pagina %d", "es": "Página %d"],
        "book.unknown": ["fr": "Inconnu", "en": "Unknown", "it": "Sconosciuto", "es": "Desconocido"],
    ]
}
