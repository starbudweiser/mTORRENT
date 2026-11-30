import Foundation
import TorkCore

enum AppLanguage: String, CaseIterable, Identifiable {
    case french = "fr"
    case english = "en"
    case italian = "it"
    case spanish = "es"

    var id: String { rawValue }

    var shortCode: String {
        switch self {
        case .french: return "FR"
        case .english: return "EN"
        case .italian: return "IT"
        case .spanish: return "ES"
        }
    }

    var displayName: String {
        switch self {
        case .french: return "Français"
        case .english: return "English"
        case .italian: return "Italiano"
        case .spanish: return "Español"
        }
    }

    static var systemDefault: AppLanguage {
        if let saved = UserDefaults.standard.string(forKey: "tork.appLanguage"),
           let lang = AppLanguage(rawValue: saved) {
            return lang
        }
        let code = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "fr"
        switch code {
        case "en": return .english
        case "it": return .italian
        case "es": return .spanish
        default: return .french
        }
    }
}

enum L10n {
    static func t(_ key: String, _ lang: AppLanguage) -> String {
        if let entry = table[key], let value = entry[lang] {
            return value
        }
        return table[key]?[.french] ?? key
    }

    static func scope(_ scope: SearchScope, _ lang: AppLanguage) -> String {
        switch scope {
        case .all: return t("scope.all", lang)
        case .movies: return t("scope.movies", lang)
        case .series: return t("scope.tv", lang)
        case .documentaries: return t("scope.documentaries", lang)
        case .tvShows: return t("scope.tvShows", lang)
        case .pcGames: return t("scope.pcGames", lang)
        case .macGames: return t("scope.macGames", lang)
        case .books: return t("scope.books", lang)
        }
    }

    static func languageFilter(_ filter: LanguageFilter, _ lang: AppLanguage) -> String {
        switch filter {
        case .french: return t("lang.french", lang)
        case .english: return t("lang.english", lang)
        }
    }

    static func quickFilter(_ filter: QuickFilter, _ lang: AppLanguage) -> String {
        switch filter {
        case .all: return t("filter.all", lang)
        case .uhd: return "2160p"
        case .fhd: return "1080p"
        case .hevc: return "HEVC"
        case .trusted: return t("filter.verified", lang)
        case .epub: return "EPUB"
        case .pdf: return "PDF"
        case .audiobook: return "Audio"
        case .comics: return t("filter.comics", lang)
        }
    }

    static func mkvModeLabel(_ mode: MkvConversionMode, _ lang: AppLanguage) -> String {
        switch mode {
        case .fast: return t("mkv.mode.fast", lang)
        case .compatible: return t("mkv.mode.compatible", lang)
        }
    }

    static func mkvModeDesc(_ mode: MkvConversionMode, _ lang: AppLanguage) -> String {
        switch mode {
        case .fast: return t("mkv.mode.fast.desc", lang)
        case .compatible: return t("mkv.mode.compatible.desc", lang)
        }
    }

    static func mkvSubLabel(_ mode: MkvSubtitleMode, _ lang: AppLanguage) -> String {
        switch mode {
        case .convertText: return t("mkv.sub.text", lang)
        case .none: return t("mkv.sub.none", lang)
        }
    }

    static func torrentStatus(_ status: Int, _ lang: AppLanguage) -> String {
        switch status {
        case 0: return t("dl.status.paused", lang)
        case 1: return t("dl.status.queuedCheck", lang)
        case 2: return t("dl.status.checking", lang)
        case 3: return t("dl.status.queued", lang)
        case 4: return t("dl.status.downloading", lang)
        case 5: return t("dl.status.queuedSeed", lang)
        case 6: return t("dl.status.seeding", lang)
        default: return t("dl.status.unknown", lang)
        }
    }

    private static let table: [String: [AppLanguage: String]] = [
        // Sidebar & sections
        "sidebar.sections": [
            .french: "SECTIONS", .english: "SECTIONS", .italian: "SEZIONI", .spanish: "SECCIONES"
        ],
        "sidebar.languages": [
            .french: "LANGUES", .english: "LANGUAGES", .italian: "LINGUE", .spanish: "IDIOMAS"
        ],
        "sidebar.filters": [
            .french: "FILTRES", .english: "FILTERS", .italian: "FILTRI", .spanish: "FILTROS"
        ],
        "sidebar.search.default": [
            .french: "Rechercher un torrent...", .english: "Search a torrent...", .italian: "Cerca un torrent...", .spanish: "Buscar un torrent..."
        ],
        "sidebar.search.books": [
            .french: "Rechercher un livre, BD, audio...", .english: "Search a book, comic, audio...", .italian: "Cerca un libro, fumetto, audio...", .spanish: "Buscar un libro, cómic, audio..."
        ],
        "sidebar.epub": [
            .french: "→ EPUB", .english: "→ EPUB", .italian: "→ EPUB", .spanish: "→ EPUB"
        ],
        "sidebar.mkv": [
            .french: "MKV → MP4", .english: "MKV → MP4", .italian: "MKV → MP4", .spanish: "MKV → MP4"
        ],
        "sidebar.doctor": [
            .french: "Vérifier les sources", .english: "Check sources", .italian: "Verifica fonti", .spanish: "Verificar fuentes"
        ],

        // Scopes
        "scope.all": [.french: "Général", .english: "All", .italian: "Generale", .spanish: "General"],
        "scope.movies": [.french: "Films", .english: "Movies", .italian: "Film", .spanish: "Películas"],
        "scope.tv": [.french: "Séries TV", .english: "TV Shows", .italian: "Serie TV", .spanish: "Series TV"],
        "scope.documentaries": [.french: "Documentaires", .english: "Documentaries", .italian: "Documentari", .spanish: "Documentales"],
        "scope.tvShows": [.french: "Émissions TV", .english: "TV Programs", .italian: "Programmi TV", .spanish: "Programas TV"],
        "scope.pcGames": [.french: "Jeux PC", .english: "PC Games", .italian: "Giochi PC", .spanish: "Juegos PC"],
        "scope.macGames": [.french: "Jeux Mac", .english: "Mac Games", .italian: "Giochi Mac", .spanish: "Juegos Mac"],
        "scope.books": [.french: "Livres, BD & Audio", .english: "Books, Comics & Audio", .italian: "Libri, Fumetti & Audio", .spanish: "Libros, Cómics y Audio"],

        // Language filters & quick filters
        "lang.french": [.french: "Français", .english: "French", .italian: "Francese", .spanish: "Francés"],
        "lang.english": [.french: "Anglais", .english: "English", .italian: "Inglese", .spanish: "Inglés"],
        "filter.all": [.french: "Tous", .english: "All", .italian: "Tutti", .spanish: "Todos"],
        "filter.verified": [.french: "Vérifiés", .english: "Verified", .italian: "Verificati", .spanish: "Verificados"],
        "filter.comics": [.french: "BD", .english: "Comics", .italian: "Fumetti", .spanish: "Cómics"],

        // Top toolbar
        "toolbar.search": [.french: "Rechercher", .english: "Search", .italian: "Cerca", .spanish: "Buscar"],
        "toolbar.downloads": [.french: "Téléchargements", .english: "Downloads", .italian: "Download", .spanish: "Descargas"],
        "toolbar.portals": [.french: "Portails", .english: "Portals", .italian: "Portali", .spanish: "Portales"],
        "toolbar.search.title": [.french: "Recherche de torrents", .english: "Torrent search", .italian: "Ricerca torrent", .spanish: "Búsqueda de torrents"],
        "toolbar.relevance": [.french: "Pertinence", .english: "Relevance", .italian: "Rilevanza", .spanish: "Relevancia"],

        // Table & Inspector & Context menu
        "table.title": [.french: "Titre", .english: "Title", .italian: "Titolo", .spanish: "Título"],
        "table.quality": [.french: "Qualité", .english: "Quality", .italian: "Qualità", .spanish: "Calidad"],
        "table.seeds": [.french: "Seeds", .english: "Seeds", .italian: "Seeds", .spanish: "Seeds"],
        "table.peers": [.french: "Peers", .english: "Peers", .italian: "Peers", .spanish: "Peers"],
        "table.size": [.french: "Taille", .english: "Size", .italian: "Dimensione", .spanish: "Tamaño"],
        "table.sources": [.french: "Sources", .english: "Sources", .italian: "Fonti", .spanish: "Fuentes"],

        "action.download": [.french: "Télécharger", .english: "Download", .italian: "Scarica", .spanish: "Descargar"],
        "action.trailer": [.french: "Regarder la bande-annonce (VF / VOSTFR)", .english: "Watch trailer", .italian: "Guarda il trailer", .spanish: "Ver tráiler"],
        "action.openExternal": [.french: "Ouvrir dans le client externe", .english: "Open in external client", .italian: "Apri nel client esterno", .spanish: "Abrir en cliente externo"],
        "action.copyMagnet": [.french: "Copier le magnet", .english: "Copy magnet", .italian: "Copia magnet", .spanish: "Copiar magnet"],
        "action.copyInfoHash": [.french: "Copier l'InfoHash", .english: "Copy InfoHash", .italian: "Copia InfoHash", .spanish: "Copiar InfoHash"],
        "action.inspect": [.french: "Inspecter", .english: "Inspect", .italian: "Ispeziona", .spanish: "Inspeccionar"],
        "action.close": [.french: "Fermer", .english: "Close", .italian: "Chiudi", .spanish: "Cerrar"],
        "action.hide": [.french: "Masquer", .english: "Hide", .italian: "Nascondi", .spanish: "Ocultar"],
        "action.retry": [.french: "Réessayer", .english: "Retry", .italian: "Riprova", .spanish: "Reintentar"],
        "action.showFinder": [.french: "Afficher dans le Finder", .english: "Show in Finder", .italian: "Mostra nel Finder", .spanish: "Mostrar en Finder"],
        "action.removeList": [.french: "Retirer de la liste", .english: "Remove from list", .italian: "Rimuovi dalla lista", .spanish: "Quitar de la lista"],

        "inspector.verifiedSource": [.french: "Source vérifiée", .english: "Verified source", .italian: "Fonte verificata", .spanish: "Fuente verificada"],
        "inspector.size": [.french: "Taille", .english: "Size", .italian: "Dimensione", .spanish: "Tamaño"],
        "inspector.seeders": [.french: "Seeders", .english: "Seeders", .italian: "Seeders", .spanish: "Seeders"],
        "inspector.leechers": [.french: "Leechers", .english: "Leechers", .italian: "Leechers", .spanish: "Leechers"],
        "inspector.category": [.french: "Catégorie", .english: "Category", .italian: "Categoria", .spanish: "Categoría"],
        "inspector.sources": [.french: "Sources", .english: "Sources", .italian: "Fonti", .spanish: "Fuentes"],
        "inspector.score": [.french: "Score", .english: "Score", .italian: "Punteggio", .spanish: "Puntuación"],
        "inspector.copyMagnetShort": [.french: "Copier magnet", .english: "Copy magnet", .italian: "Copia magnet", .spanish: "Copiar magnet"],
        "inspector.extClientShort": [.french: "Client ext.", .english: "Ext. client", .italian: "Client est.", .spanish: "Cliente ext."],
        "inspector.empty.title": [.french: "Aucun torrent sélectionné", .english: "No torrent selected", .italian: "Nessun torrent selezionato", .spanish: "Ningún torrent seleccionado"],
        "inspector.empty.subtitle": [.french: "Sélectionnez une ligne pour afficher les détails et trackers.", .english: "Select a row to display details and trackers.", .italian: "Seleziona una riga per vedere dettagli e tracker.", .spanish: "Selecciona una fila para ver detalles y trackers."],

        // Downloads
        "dl.empty.title": [.french: "Aucun téléchargement actif", .english: "No active downloads", .italian: "Nessun download attivo", .spanish: "Sin descargas activas"],
        "dl.empty.subtitle": [.french: "Sélectionnez un résultat et cliquez sur « Télécharger ».", .english: "Select a result and click \"Download\".", .italian: "Seleziona un risultato e clicca su «Scarica».", .spanish: "Selecciona un resultado y pulsa «Descargar»."],
        "dl.peers": [.french: "pairs", .english: "peers", .italian: "peer", .spanish: "pares"],
        "dl.updating": [.french: "Mise à jour…", .english: "Updating…", .italian: "Aggiornamento…", .spanish: "Actualizando…"],
        "dl.convertEpub": [.french: "Convertir en EPUB / KEPUB…", .english: "Convert to EPUB / KEPUB…", .italian: "Converti in EPUB / KEPUB…", .spanish: "Convertir a EPUB / KEPUB…"],
        "dl.status.paused": [.french: "En pause", .english: "Paused", .italian: "In pausa", .spanish: "En pausa"],
        "dl.status.queuedCheck": [.french: "Vérification en attente", .english: "Queued for check", .italian: "In attesa di verifica", .spanish: "En espera de verificación"],
        "dl.status.checking": [.french: "Vérification", .english: "Checking", .italian: "Verifica", .spanish: "Verificando"],
        "dl.status.queued": [.french: "En attente", .english: "Queued", .italian: "In coda", .spanish: "En cola"],
        "dl.status.downloading": [.french: "Téléchargement", .english: "Downloading", .italian: "Download", .spanish: "Descargando"],
        "dl.status.queuedSeed": [.french: "Partage en attente", .english: "Queued to seed", .italian: "In attesa di seed", .spanish: "En espera de compartir"],
        "dl.status.seeding": [.french: "Terminé • En partage", .english: "Completed • Seeding", .italian: "Completato • In condivisione", .spanish: "Completado • Compartiendo"],
        "dl.status.unknown": [.french: "Inconnu", .english: "Unknown", .italian: "Sconosciuto", .spanish: "Desconocido"],

        // Doctor
        "doctor.title": [.french: "État des sources", .english: "Source status", .italian: "Stato delle fonti", .spanish: "Estado de las fuentes"],
        "doctor.checking": [.french: "Vérification de la connectivité…", .english: "Checking connectivity…", .italian: "Verifica connettività…", .spanish: "Verificando conectividad…"],
        "doctor.results": [.french: "résultats", .english: "results", .italian: "risultati", .spanish: "resultados"],

        // Portals
        "portals.title": [.french: "Portails & Catégories", .english: "Portals & Categories", .italian: "Portali e Categorie", .spanish: "Portales y Categorías"],
        "portals.empty.title": [.french: "Aucun résultat", .english: "No results", .italian: "Nessun risultato", .spanish: "Sin resultados"],
        "portals.empty.subtitle": [.french: "Essayez une autre catégorie ou désactivez le filtre de langue.", .english: "Try another category or disable the language filter.", .italian: "Prova un'altra categoria o disattiva il filtro lingua.", .spanish: "Prueba otra categoría o desactiva el filtro de idioma."],
        "portals.more": [.french: "Plus de fichiers", .english: "Load more", .italian: "Altri file", .spanish: "Más archivos"],

        // Trailer
        "trailer.titlePrefix": [.french: "Bande-annonce", .english: "Trailer", .italian: "Trailer", .spanish: "Tráiler"],
        "trailer.searching": [.french: "Recherche de la bande-annonce VF / VOSTFR…", .english: "Searching for trailer…", .italian: "Ricerca del trailer…", .spanish: "Buscando el tráiler…"],
        "trailer.unavailable": [.french: "Aucune bande-annonce disponible", .english: "No trailer available", .italian: "Nessun trailer disponibile", .spanish: "No hay tráiler disponible"],
        "trailer.open": [.french: "Ouvrir", .english: "Open", .italian: "Apri", .spanish: "Abrir"],

        // EPUB Converter
        "epub.title": [.french: "Convertisseur → EPUB liseuse", .english: "Converter → E-reader EPUB", .italian: "Convertitore → EPUB e-reader", .spanish: "Conversor → EPUB lector"],
        "epub.formats": [.french: "BD : CBZ, CBR, CB7, CBT, PDF, dossier d'images  •  Livres : PDF, TXT, MD, HTML, RTF, DOCX, FB2", .english: "Comics: CBZ, CBR, CB7, CBT, PDF, image folder  •  Books: PDF, TXT, MD, HTML, RTF, DOCX, FB2", .italian: "Fumetti: CBZ, CBR, CB7, CBT, PDF, cartella immagini  •  Libri: PDF, TXT, MD, HTML, RTF, DOCX, FB2", .spanish: "Cómics: CBZ, CBR, CB7, CBT, PDF, carpeta de imágenes  •  Libros: PDF, TXT, MD, HTML, RTF, DOCX, FB2"],
        "epub.field.title": [.french: "Titre", .english: "Title", .italian: "Titolo", .spanish: "Título"],
        "epub.field.author": [.french: "Auteur", .english: "Author", .italian: "Autore", .spanish: "Autor"],
        "epub.field.mode": [.french: "Mode de mise en page", .english: "Layout mode", .italian: "Modalità layout", .spanish: "Modo de diseño"],
        "epub.field.lang": [.french: "Langue", .english: "Language", .italian: "Lingua", .spanish: "Idioma"],
        "epub.eink": [.french: "Optimiser pour liseuse e-ink (niveaux de gris, fichier allégé)", .english: "Optimize for e-ink reader (grayscale, lighter file)", .italian: "Ottimizza per e-reader e-ink (scala di grigi, file leggero)", .spanish: "Optimizar para lector e-ink (escala de grises, archivo ligero)"],
        "epub.kepub": [.french: "Format KEPUB (.kepub.epub) recommandé pour Kobo", .english: "KEPUB format (.kepub.epub) recommended for Kobo", .italian: "Formato KEPUB (.kepub.epub) consigliato per Kobo", .spanish: "Formato KEPUB (.kepub.epub) recomendado para Kobo"],
        "epub.noDevice": [.french: "Aucune liseuse Kobo détectée (branchez en USB)", .english: "No Kobo e-reader detected (connect via USB)", .italian: "Nessun e-reader Kobo rilevato (collega via USB)", .spanish: "Ningún lector Kobo detectado (conecta por USB)"],
        "epub.default": [.french: "Défaut", .english: "Default", .italian: "Predefinito", .spanish: "Predeterminado"],
        "epub.folderBtn": [.french: "Dossier liseuse…", .english: "E-reader folder…", .italian: "Cartella e-reader…", .spanish: "Carpeta lector…"],
        "epub.eject": [.french: "Éjecter la Kobo automatiquement après l'envoi", .english: "Eject Kobo automatically after transfer", .italian: "Espelli Kobo automaticamente dopo l'invio", .spanish: "Expulsar Kobo automáticamente tras enviar"],
        "epub.converting": [.french: "Conversion…", .english: "Converting…", .italian: "Conversione…", .spanish: "Convirtiendo…"],
        "epub.convertBtn": [.french: "Convertir en EPUB", .english: "Convert to EPUB", .italian: "Converti in EPUB", .spanish: "Convertir a EPUB"],
        "epub.convertKepubBtn": [.french: "Convertir en KEPUB", .english: "Convert to KEPUB", .italian: "Converti in KEPUB", .spanish: "Convertir a KEPUB"],

        // MKV -> MP4 Converter
        "mkv.title": [.french: "Convertisseur MKV → MP4", .english: "MKV → MP4 Converter", .italian: "Convertitore MKV → MP4", .spanish: "Conversor MKV → MP4"],
        "mkv.subtitle": [.french: "Remuxage sans ré-encodage vidéo • file d'attente par lots", .english: "Lossless video remuxing • batch queue", .italian: "Remuxing senza ricodifica video • coda in batch", .spanish: "Remuxeo sin recodificar vídeo • cola por lotes"],
        "mkv.mode.label": [.french: "Mode de conversion", .english: "Conversion mode", .italian: "Modalità di conversione", .spanish: "Modo de conversión"],
        "mkv.mode.fast": [.french: "Rapide (Remux)", .english: "Fast (Remux)", .italian: "Veloce (Remux)", .spanish: "Rápido (Remux)"],
        "mkv.mode.compatible": [.french: "Compatibilité max", .english: "Max compatibility", .italian: "Compatibilità max", .spanish: "Compatibilidad máx."],
        "mkv.mode.fast.desc": [.french: "Copie directe vidéo/audio sans ré-encodage (ultra-rapide, qualité identique à la source).", .english: "Direct video/audio stream copy without re-encoding (ultra-fast, identical source quality).", .italian: "Copia diretta video/audio senza ricodifica (ultraveloce, qualità identica alla sorgente).", .spanish: "Copia directa vídeo/audio sin recodificar (ultrarrápido, calidad idéntica al origen)."],
        "mkv.mode.compatible.desc": [.french: "Vidéo inchangée (si H.264/HEVC), audio converti en AAC stéréo pour une lecture universelle.", .english: "Video untouched (if H.264/HEVC), audio converted to stereo AAC for universal playback.", .italian: "Video invariato (se H.264/HEVC), audio convertito in AAC stereo per riproduzione universale.", .spanish: "Vídeo intacto (si H.264/HEVC), audio convertido a AAC estéreo para reproducción universal."],
        "about.menu": [.french: "À propos de mTORRENT", .english: "About mTORRENT", .italian: "Informazioni su mTORRENT", .spanish: "Acerca de mTORRENT"],
        "about.version": [.french: "Version %@ (%@)", .english: "Version %@ (%@)", .italian: "Versione %@ (%@)", .spanish: "Versión %@ (%@)"],
        "about.tagline": [.french: "Cherche des torrents sur plusieurs sources et les télécharge avec Transmission.", .english: "Searches several sources for torrents and downloads them with Transmission.", .italian: "Cerca torrent su più fonti e li scarica con Transmission.", .spanish: "Busca torrents en varias fuentes y los descarga con Transmission."],
        "about.license": [.french: "Licence MIT. © 2026 Starbudweiser.", .english: "MIT License. © 2026 Starbudweiser.", .italian: "Licenza MIT. © 2026 Starbudweiser.", .spanish: "Licencia MIT. © 2026 Starbudweiser."],
        "about.disclaimer": [.french: "Fourni en l'état, sans garantie. Vous êtes responsable des contenus que vous téléchargez et du respect des droits d'auteur.", .english: "Provided as is, without warranty. You are responsible for what you download and for respecting copyright.", .italian: "Fornito così com'è, senza garanzia. Sei responsabile di ciò che scarichi e del rispetto del diritto d'autore.", .spanish: "Se ofrece tal cual, sin garantía. Usted es responsable de lo que descarga y de respetar los derechos de autor."],
        "about.credit": [.french: "Portage de tork (melqtx, MIT). Embarque Transmission (GPL) et kepubify (MIT), sans lien avec leurs auteurs. DESKTOP MAC TOOLKIT.", .english: "Port of tork (melqtx, MIT). Includes Transmission (GPL) and kepubify (MIT); not affiliated with their authors. DESKTOP MAC TOOLKIT.", .italian: "Porting di tork (melqtx, MIT). Include Transmission (GPL) e kepubify (MIT), senza legami con i loro autori. DESKTOP MAC TOOLKIT.", .spanish: "Adaptación de tork (melqtx, MIT). Incluye Transmission (GPL) y kepubify (MIT), sin relación con sus autores. DESKTOP MAC TOOLKIT."],
        "about.support": [.french: "Soutenir le projet", .english: "Support the project", .italian: "Sostieni il progetto", .spanish: "Apoyar el proyecto"],
        "settings.menu": [.french: "Réglages…", .english: "Settings…", .italian: "Impostazioni…", .spanish: "Ajustes…"],
        "settings.title": [.french: "Réglages", .english: "Settings", .italian: "Impostazioni", .spanish: "Ajustes"],
        "upd.title": [.french: "Mises à jour", .english: "Updates", .italian: "Aggiornamenti", .spanish: "Actualizaciones"],
        "upd.auto": [.french: "Installer automatiquement les mises à jour", .english: "Install updates automatically", .italian: "Installa automaticamente gli aggiornamenti", .spanish: "Instalar las actualizaciones automáticamente"],
        "upd.check": [.french: "Rechercher une mise à jour", .english: "Check for updates", .italian: "Cerca aggiornamenti", .spanish: "Buscar actualizaciones"],
        "upd.install": [.french: "Installer la version %@", .english: "Install version %@", .italian: "Installa la versione %@", .spanish: "Instalar la versión %@"],
        "upd.version": [.french: "Version installée : %@", .english: "Installed version: %@", .italian: "Versione installata: %@", .spanish: "Versión instalada: %@"],
        "upd.checking": [.french: "Recherche en cours…", .english: "Checking…", .italian: "Ricerca in corso…", .spanish: "Buscando…"],
        "upd.uptodate": [.french: "mTORRENT est à jour (version %@).", .english: "mTORRENT is up to date (version %@).", .italian: "mTORRENT è aggiornato (versione %@).", .spanish: "mTORRENT está actualizado (versión %@)."],
        "upd.available": [.french: "La version %@ est disponible.", .english: "Version %@ is available.", .italian: "La versione %@ è disponibile.", .spanish: "La versión %@ está disponible."],
        "upd.downloading": [.french: "Téléchargement et installation, l'application va redémarrer.", .english: "Downloading and installing, the app will restart.", .italian: "Download e installazione, l'app si riavvierà.", .spanish: "Descargando e instalando, la aplicación se reiniciará."],
        "upd.failed": [.french: "Échec de la mise à jour : %@", .english: "Update failed: %@", .italian: "Aggiornamento non riuscito: %@", .spanish: "Error de actualización: %@"],
        "upd.busy": [.french: "Un traitement est en cours : l'installation attendra sa fin.", .english: "A task is running: the installation will wait until it ends.", .italian: "Un'operazione è in corso: l'installazione attenderà la fine.", .spanish: "Hay una tarea en curso: la instalación esperará a que termine."],
        "upd.err.none": [.french: "aucune version publiée.", .english: "no published release.", .italian: "nessuna versione pubblicata.", .spanish: "ninguna versión publicada."],
        "upd.err.download": [.french: "téléchargement impossible.", .english: "download failed.", .italian: "download impossibile.", .spanish: "descarga imposible."],
        "upd.err.signature": [.french: "signature invalide.", .english: "invalid signature.", .italian: "firma non valida.", .spanish: "firma no válida."],
        "upd.err.version": [.french: "la version reçue n'est pas plus récente.", .english: "the received version is not newer.", .italian: "la versione ricevuta non è più recente.", .spanish: "la versión recibida no es más reciente."],
        "mkv.sub.label": [.french: "Sous-titres", .english: "Subtitles", .italian: "Sottotitoli", .spanish: "Subtítulos"],
        "mkv.sub.text": [.french: "Sous-titres (mov_text)", .english: "Subtitles (mov_text)", .italian: "Sottotitoli (mov_text)", .spanish: "Subtítulos (mov_text)"],
        "mkv.sub.none": [.french: "Sans sous-titres", .english: "No subtitles", .italian: "Senza sottotitoli", .spanish: "Sin subtítulos"],
        "mkv.outFolder": [.french: "Dossier de sortie :", .english: "Output folder:", .italian: "Cartella di uscita:", .spanish: "Carpeta de salida:"],
        "mkv.sameFolder": [.french: "Même dossier que chaque fichier source", .english: "Same folder as each source file", .italian: "Stessa cartella di ogni file sorgente", .spanish: "Misma carpeta que cada archivo origen"],
        "mkv.default": [.french: "Par défaut", .english: "Default", .italian: "Predefinito", .spanish: "Predeterminado"],
        "mkv.choose": [.french: "Choisir…", .english: "Choose…", .italian: "Scegli…", .spanish: "Elegir…"],
        "mkv.deleteSource": [.french: "Supprimer les fichiers MKV source après conversion réussie", .english: "Delete source MKV files after successful conversion", .italian: "Elimina i file MKV sorgente dopo la conversione riuscita", .spanish: "Eliminar los archivos MKV origen tras convertir con éxito"],
        "mkv.queue": [.french: "File d'attente", .english: "Queue", .italian: "Coda", .spanish: "Cola"],
        "mkv.done": [.french: "terminé(s)", .english: "completed", .italian: "completati", .spanish: "completados"],
        "mkv.clearDone": [.french: "Purger terminés", .english: "Clear completed", .italian: "Pulisci completati", .spanish: "Limpiar completados"],
        "mkv.clearAll": [.french: "Tout vider", .english: "Clear all", .italian: "Svuota tutto", .spanish: "Vaciar todo"],
        "mkv.addFiles": [.french: "Ajouter MKV / Dossier…", .english: "Add MKV / Folder…", .italian: "Aggiungi MKV / Cartella…", .spanish: "Añadir MKV / Carpeta…"],
        "mkv.dropTitle": [.french: "Glissez des fichiers .mkv ou des dossiers ici", .english: "Drop .mkv files or folders here", .italian: "Trascina qui file .mkv o cartelle", .spanish: "Arrastra archivos .mkv o carpetas aquí"],
        "mkv.dropSubtitle": [.french: "Vous pouvez ajouter plusieurs centaines de fichiers en une fois.", .english: "You can add hundreds of files at once.", .italian: "Puoi aggiungere centinaia di file in una sola volta.", .spanish: "Puedes añadir cientos de archivos a la vez."],
        "mkv.ffmpegMissing": [.french: "ffmpeg requis (brew install ffmpeg)", .english: "ffmpeg required (brew install ffmpeg)", .italian: "ffmpeg richiesto (brew install ffmpeg)", .spanish: "ffmpeg requerido (brew install ffmpeg)"],
        "mkv.losslessNote": [.french: "Qualité vidéo 100 % préservée (flux copié sans ré-encodage)", .english: "100% video quality preserved (stream copied without re-encoding)", .italian: "Qualità video 100% preservata (flusso copiato senza ricodifica)", .spanish: "Calidad de vídeo 100 % preservada (flujo copiado sin recodificar)"],
        "mkv.stopQueue": [.french: "Arrêter la file", .english: "Stop queue", .italian: "Ferma coda", .spanish: "Detener cola"],
        "mkv.convert": [.french: "Convertir", .english: "Convert", .italian: "Converti", .spanish: "Convertir"]
    ]
}
