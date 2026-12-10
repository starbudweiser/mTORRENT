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
        let code = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "en"
        switch code {
        case "fr": return .french
        case "en": return .english
        case "it": return .italian
        case "es": return .spanish
        default: return .english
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

    /// Texte dans la langue choisie, pour le code hors des vues.
    static func t(_ key: String) -> String { t(key, .systemDefault) }

    static func f(_ key: String, _ lang: AppLanguage = .systemDefault, _ args: CVarArg...) -> String {
        String(format: t(key, lang), arguments: args)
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
        case .android: return "Android (APK)"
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

    static func epubMode(_ mode: EpubConversionMode, _ lang: AppLanguage) -> String {
        switch mode {
        case .auto: return t("epub.mode.auto", lang)
        case .comicFixedLayout: return t("epub.mode.comic", lang)
        case .bookReflowable: return t("epub.mode.book", lang)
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
        "subs.title": [.french: "Sous-titres", .english: "Subtitles", .italian: "Sottotitoli", .spanish: "Subtítulos"],
        "subs.menu": [.french: "Chercher des sous-titres…", .english: "Find subtitles…", .italian: "Cerca sottotitoli…", .spanish: "Buscar subtítulos…"],
        "subs.allVideos": [.french: "Tous les épisodes", .english: "All episodes", .italian: "Tutti gli episodi", .spanish: "Todos los episodios"],
        "subs.otherLanguage": [.french: "Autre langue…", .english: "Other language…", .italian: "Altra lingua…", .spanish: "Otro idioma…"],
        "subs.note": [.french: "Enregistrés à côté de la vidéo, sous le même nom (.fr.srt, .en.srt).", .english: "Saved next to the video under the same name (.fr.srt, .en.srt).", .italian: "Salvati accanto al video con lo stesso nome (.fr.srt, .en.srt).", .spanish: "Se guardan junto al vídeo con el mismo nombre (.fr.srt, .en.srt)."],
        "subs.saved": [.french: "✓ %d sous-titre(s) enregistré(s) à côté de la vidéo.", .english: "✓ %d subtitle file(s) saved next to the video.", .italian: "✓ %d file di sottotitoli salvati accanto al video.", .spanish: "✓ %d archivo(s) de subtítulos guardados junto al vídeo."],
        "subs.failed": [.french: "Échec : %@", .english: "Failed: %@", .italian: "Errore: %@", .spanish: "Error: %@"],
        "subs.matches": [.french: "Correspond au fichier", .english: "Matches the file", .italian: "Corrisponde al file", .spanish: "Coincide con el archivo"],
        "subs.downloads": [.french: "%d téléch.", .english: "%d downloads", .italian: "%d download", .spanish: "%d descargas"],
        "subs.none": [.french: "Aucun sous-titre trouvé.", .english: "No subtitle found.", .italian: "Nessun sottotitolo trovato.", .spanish: "No se encontraron subtítulos."],
        "subs.pickLanguage": [.french: "Choisissez une langue.", .english: "Choose a language.", .italian: "Scegli una lingua.", .spanish: "Elige un idioma."],
        "subs.noVideo": [.french: "Aucune vidéo trouvée dans ce téléchargement. Si les fichiers ne sont pas encore listés, réessayez dans un instant.", .english: "No video found in this download. If the files are not listed yet, try again shortly.", .italian: "Nessun video in questo download. Se i file non sono ancora elencati, riprova tra poco.", .spanish: "No hay ningún vídeo en esta descarga. Si aún no aparecen los archivos, vuelve a intentarlo."],
        "action.cancel": [.french: "Annuler", .english: "Cancel", .italian: "Annulla", .spanish: "Cancelar"],
        "action.apply": [.french: "Appliquer", .english: "Apply", .italian: "Applica", .spanish: "Aplicar"],
        "notify.done": [.french: "Téléchargement terminé", .english: "Download complete", .italian: "Download completato", .spanish: "Descarga completada"],
        "notify.watchNew": [.french: "Nouveauté dans une recherche suivie", .english: "New result in a followed search", .italian: "Novità in una ricerca seguita", .spanish: "Novedad en una búsqueda seguida"],
        "notify.watchStarted": [.french: "Nouveauté en téléchargement", .english: "New item downloading", .italian: "Novità in download", .spanish: "Novedad descargándose"],
        "settings.textSize": [.french: "Taille du texte", .english: "Text size", .italian: "Dimensione del testo", .spanish: "Tamaño del texto"],
        "settings.downloads": [.french: "Téléchargements", .english: "Downloads", .italian: "Download", .spanish: "Descargas"],
        "settings.after": [.french: "À la fin d'un téléchargement", .english: "When a download finishes", .italian: "Al termine di un download", .spanish: "Al terminar una descarga"],
        "limits.down": [.french: "Débit de réception", .english: "Download speed", .italian: "Velocità di download", .spanish: "Velocidad de descarga"],
        "limits.up": [.french: "Débit d'envoi", .english: "Upload speed", .italian: "Velocità di upload", .spanish: "Velocidad de subida"],
        "limits.ratio": [.french: "Arrêter le partage au ratio", .english: "Stop seeding at ratio", .italian: "Ferma la condivisione al ratio", .spanish: "Dejar de compartir con ratio"],
        "limits.idle": [.french: "Arrêter le partage inactif après", .english: "Stop idle seeding after", .italian: "Ferma la condivisione inattiva dopo", .spanish: "Detener si no hay actividad en"],
        "limits.none": [.french: "Sans limite", .english: "No limit", .italian: "Nessun limite", .spanish: "Sin límite"],
        "limits.stopAtEnd": [.french: "Dès la fin", .english: "As soon as done", .italian: "Subito", .spanish: "Al terminar"],
        "auto.mkv": [.french: "Convertir les MKV en MP4", .english: "Convert MKV files to MP4", .italian: "Converti i file MKV in MP4", .spanish: "Convertir los MKV a MP4"],
        "auto.books": [.french: "Envoyer les livres et BD sur la Kobo (dès qu'elle est branchée)", .english: "Send books and comics to the Kobo (once it is connected)", .italian: "Invia libri e fumetti al Kobo (appena collegato)", .spanish: "Enviar libros y cómics al Kobo (en cuanto se conecte)"],
        "disk.title": [.french: "Espace disque insuffisant", .english: "Not enough disk space", .italian: "Spazio su disco insufficiente", .spanish: "No hay suficiente espacio"],
        "disk.message": [.french: "Ce téléchargement pèse %@ et il reste %@ sur le disque.", .english: "This download is %@ and the disk has %@ left.", .italian: "Il download pesa %@ e sul disco restano %@.", .spanish: "La descarga ocupa %@ y quedan %@ en el disco."],
        "disk.anyway": [.french: "Télécharger quand même", .english: "Download anyway", .italian: "Scarica comunque", .spanish: "Descargar de todos modos"],
        "delete.menu": [.french: "Supprimer avec les fichiers…", .english: "Delete with files…", .italian: "Elimina con i file…", .spanish: "Eliminar con los archivos…"],
        "delete.title": [.french: "Supprimer ce téléchargement ?", .english: "Delete this download?", .italian: "Eliminare questo download?", .spanish: "¿Eliminar esta descarga?"],
        "delete.message": [.french: "« %@ » sera retiré de la liste et ses fichiers iront à la corbeille.", .english: "“%@” will be removed from the list and its files moved to the Trash.", .italian: "«%@» verrà rimosso dalla lista e i file spostati nel Cestino.", .spanish: "«%@» se quitará de la lista y sus archivos irán a la papelera."],
        "delete.confirm": [.french: "Mettre à la corbeille", .english: "Move to Trash", .italian: "Sposta nel Cestino", .spanish: "Mover a la papelera"],
        "files.title": [.french: "Choisir les fichiers", .english: "Choose files", .italian: "Scegli i file", .spanish: "Elegir archivos"],
        "files.menu": [.french: "Choisir les fichiers…", .english: "Choose files…", .italian: "Scegli i file…", .spanish: "Elegir archivos…"],
        "files.waiting": [.french: "La liste des fichiers n'est pas encore arrivée.", .english: "The file list has not arrived yet.", .italian: "L'elenco dei file non è ancora arrivato.", .spanish: "La lista de archivos aún no ha llegado."],
        "files.all": [.french: "Tout", .english: "All", .italian: "Tutti", .spanish: "Todo"],
        "files.none": [.french: "Rien", .english: "None", .italian: "Nessuno", .spanish: "Nada"],
        "watch.title": [.french: "Recherches suivies", .english: "Followed searches", .italian: "Ricerche seguite", .spanish: "Búsquedas seguidas"],
        "watch.hint": [.french: "Les recherches sont relancées toutes les deux heures tant que mTORRENT est ouvert. Pour une série, chaque nouvel épisode n'est signalé qu'une fois.", .english: "Searches run again every two hours while mTORRENT is open. For a series, each new episode is reported once.", .italian: "Le ricerche vengono ripetute ogni due ore finché mTORRENT è aperto. Per una serie, ogni nuovo episodio viene segnalato una sola volta.", .spanish: "Las búsquedas se repiten cada dos horas mientras mTORRENT está abierto. En una serie, cada episodio nuevo se avisa una sola vez."],
        "watch.empty": [.french: "Aucune recherche suivie.", .english: "No followed search.", .italian: "Nessuna ricerca seguita.", .spanish: "Ninguna búsqueda seguida."],
        "watch.add": [.french: "Suivre « %@ »", .english: "Follow “%@”", .italian: "Segui «%@»", .spanish: "Seguir «%@»"],
        "watch.addEmpty": [.french: "Saisissez d'abord une recherche", .english: "Enter a search first", .italian: "Inserisci prima una ricerca", .spanish: "Escribe antes una búsqueda"],
        "watch.auto": [.french: "Télécharger seul", .english: "Auto-download", .italian: "Scarica da solo", .spanish: "Descargar solo"],
        "watch.check": [.french: "Vérifier maintenant", .english: "Check now", .italian: "Controlla ora", .spanish: "Comprobar ahora"],
        "history.title": [.french: "Historique", .english: "History", .italian: "Cronologia", .spanish: "Historial"],
        "history.searches": [.french: "Recherches récentes", .english: "Recent searches", .italian: "Ricerche recenti", .spanish: "Búsquedas recientes"],
        "history.downloads": [.french: "Téléchargements passés", .english: "Past downloads", .italian: "Download passati", .spanish: "Descargas anteriores"],
        "history.clear": [.french: "Effacer l'historique", .english: "Clear history", .italian: "Cancella cronologia", .spanish: "Borrar historial"],
        "history.done": [.french: "Déjà téléchargé", .english: "Already downloaded", .italian: "Già scaricato", .spanish: "Ya descargado"],
        "appearance.dark": [.french: "Sombre", .english: "Dark", .italian: "Scuro", .spanish: "Oscuro"],
        "appearance.light": [.french: "Sable", .english: "Sand", .italian: "Sabbia", .spanish: "Arena"],
        "appearance.system": [.french: "Auto", .english: "Auto", .italian: "Auto", .spanish: "Auto"],
        "toolbar.relevance.help": [.french: "Revenir au tri par score de pertinence", .english: "Sort by relevance score again", .italian: "Torna all'ordine per rilevanza", .spanish: "Volver a ordenar por relevancia"],
        "toolbar.portals.help": [.french: "Explorer les torrents par catégorie et par portail", .english: "Browse torrents by category and portal", .italian: "Sfoglia i torrent per categoria e portale", .spanish: "Explorar torrents por categoría y portal"],
        "search.querying": [.french: "Interrogation de %@…", .english: "Querying %@…", .italian: "Interrogazione di %@…", .spanish: "Consultando %@…"],
        "search.running": [.french: "Recherche en cours…", .english: "Searching…", .italian: "Ricerca in corso…", .spanish: "Buscando…"],
        "search.count": [.french: "%d sur %d résultats • %d ms", .english: "%d of %d results • %d ms", .italian: "%d di %d risultati • %d ms", .spanish: "%d de %d resultados • %d ms"],
        "empty.filtered": [.french: "Aucun résultat ne correspond à ce filtre.", .english: "No result matches this filter.", .italian: "Nessun risultato per questo filtro.", .spanish: "Ningún resultado coincide con este filtro."],
        "empty.all": [.french: "Saisissez un titre ou un mot-clé pour lancer la recherche.", .english: "Enter a title or keyword to start searching.", .italian: "Inserisci un titolo o una parola chiave per cercare.", .spanish: "Escribe un título o una palabra clave para buscar."],
        "empty.movies": [.french: "Recherche ciblée pour les films (HD, 4K/UHD, BluRay, WEB-DL…).", .english: "Movie search (HD, 4K/UHD, BluRay, WEB-DL…).", .italian: "Ricerca di film (HD, 4K/UHD, BluRay, WEB-DL…).", .spanish: "Búsqueda de películas (HD, 4K/UHD, BluRay, WEB-DL…)."],
        "empty.series": [.french: "Recherche ciblée pour les séries TV (saisons, épisodes, HD/4K…).", .english: "TV show search (seasons, episodes, HD/4K…).", .italian: "Ricerca di serie TV (stagioni, episodi, HD/4K…).", .spanish: "Búsqueda de series (temporadas, episodios, HD/4K…)."],
        "empty.documentaries": [.french: "Recherche ciblée pour les documentaires (films et séries TV).", .english: "Documentary search (films and series).", .italian: "Ricerca di documentari (film e serie).", .spanish: "Búsqueda de documentales (películas y series)."],
        "empty.tvShows": [.french: "Recherche ciblée pour les émissions TV.", .english: "TV program search.", .italian: "Ricerca di programmi TV.", .spanish: "Búsqueda de programas de TV."],
        "empty.pcGames": [.french: "Recherche ciblée pour les jeux PC.", .english: "PC game search.", .italian: "Ricerca di giochi PC.", .spanish: "Búsqueda de juegos de PC."],
        "empty.macGames": [.french: "Recherche ciblée pour les jeux Mac.", .english: "Mac game search.", .italian: "Ricerca di giochi Mac.", .spanish: "Búsqueda de juegos de Mac."],
        "empty.android": [.french: "Recherche ciblée pour les applications et jeux Android (APK).", .english: "Search for Android apps and games (APK).", .italian: "Ricerca di app e giochi Android (APK).", .spanish: "Búsqueda de aplicaciones y juegos Android (APK)."],
        "empty.books": [.french: "Recherche ciblée pour e-books, BD/comics et livres audio numériques (EPUB, PDF, CBZ, CBR, MP3, M4B…).", .english: "Search for e-books, comics and digital audiobooks (EPUB, PDF, CBZ, CBR, MP3, M4B…).", .italian: "Ricerca di e-book, fumetti e audiolibri (EPUB, PDF, CBZ, CBR, MP3, M4B…).", .spanish: "Búsqueda de e-books, cómics y audiolibros (EPUB, PDF, CBZ, CBR, MP3, M4B…)."],
        "cat.movie": [.french: "Film", .english: "Movie", .italian: "Film", .spanish: "Película"],
        "cat.tv": [.french: "Série / TV", .english: "Series / TV", .italian: "Serie / TV", .spanish: "Serie / TV"],
        "cat.pcGame": [.french: "Jeu PC", .english: "PC game", .italian: "Gioco PC", .spanish: "Juego de PC"],
        "cat.macGame": [.french: "Jeu Mac", .english: "Mac game", .italian: "Gioco Mac", .spanish: "Juego de Mac"],
        "cat.ebook": [.french: "E-book", .english: "E-book", .italian: "E-book", .spanish: "E-book"],
        "cat.comics": [.french: "BD / Comics", .english: "Comics", .italian: "Fumetti", .spanish: "Cómics"],
        "cat.audiobook": [.french: "Livre audio", .english: "Audiobook", .italian: "Audiolibro", .spanish: "Audiolibro"],
        "cat.literature": [.french: "Littérature", .english: "Literature", .italian: "Letteratura", .spanish: "Literatura"],
        "cat.anime": [.french: "Anime", .english: "Anime", .italian: "Anime", .spanish: "Anime"],
        "cat.movies": [.french: "Films", .english: "Movies", .italian: "Film", .spanish: "Películas"],
        "dl.updateEngine": [.french: "MàJ → %@", .english: "Update → %@", .italian: "Aggiorna → %@", .spanish: "Actualizar → %@"],
        "dl.done": [.french: "Terminé", .english: "Completed", .italian: "Completato", .spanish: "Completado"],
        "dl.convertEpub.help": [.french: "Convertir en EPUB pour liseuse", .english: "Convert to EPUB for e-reader", .italian: "Converti in EPUB per e-reader", .spanish: "Convertir a EPUB para lector"],
        "dl.resume": [.french: "Reprendre", .english: "Resume", .italian: "Riprendi", .spanish: "Reanudar"],
        "dl.pause": [.french: "Mettre en pause", .english: "Pause", .italian: "Metti in pausa", .spanish: "Pausar"],
        "dl.remove": [.french: "Retirer", .english: "Remove", .italian: "Rimuovi", .spanish: "Quitar"],
        "action.download.help": [.french: "Télécharger", .english: "Download", .italian: "Scarica", .spanish: "Descargar"],
        "action.refresh": [.french: "Actualiser", .english: "Refresh", .italian: "Aggiorna", .spanish: "Actualizar"],
        "doctor.count": [.french: "%d résultats", .english: "%d results", .italian: "%d risultati", .spanish: "%d resultados"],
        "doctor.error": [.french: "Erreur", .english: "Error", .italian: "Errore", .spanish: "Error"],
        "epub.drop": [.french: "Glisser-déposer ou choisir un fichier / dossier", .english: "Drop or choose a file / folder", .italian: "Trascina o scegli un file / cartella", .spanish: "Arrastra o elige un archivo / carpeta"],
        "epub.field.title.placeholder": [.french: "Titre du livre / BD", .english: "Book / comic title", .italian: "Titolo del libro / fumetto", .spanish: "Título del libro / cómic"],
        "epub.unknownAuthor": [.french: "Inconnu", .english: "Unknown", .italian: "Sconosciuto", .spanish: "Desconocido"],
        "epub.mode.auto": [.french: "Automatique", .english: "Automatic", .italian: "Automatico", .spanish: "Automático"],
        "epub.mode.comic": [.french: "BD / Manga (Pages fixes)", .english: "Comic / Manga (fixed pages)", .italian: "Fumetto / Manga (pagine fisse)", .spanish: "Cómic / Manga (páginas fijas)"],
        "epub.mode.book": [.french: "Livre (Texte fluide)", .english: "Book (reflowable text)", .italian: "Libro (testo fluido)", .spanish: "Libro (texto fluido)"],
        "epub.free": [.french: "%@ libres", .english: "%@ free", .italian: "%@ liberi", .spanish: "%@ libres"],
        "epub.destination": [.french: "Destination : %@", .english: "Destination: %@", .italian: "Destinazione: %@", .spanish: "Destino: %@"],
        "epub.folder": [.french: "Dossier : %@", .english: "Folder: %@", .italian: "Cartella: %@", .spanish: "Carpeta: %@"],
        "epub.batchDone": [.french: "%d fichiers convertis dans %@/", .english: "%d files converted in %@/", .italian: "%d file convertiti in %@/", .spanish: "%d archivos convertidos en %@/"],
        "epub.pages": [.french: "%d pages • %@", .english: "%d pages • %@", .italian: "%d pagine • %@", .spanish: "%d páginas • %@"],
        "epub.chapters": [.french: "%d chapitres • %@", .english: "%d chapters • %@", .italian: "%d capitoli • %@", .spanish: "%d capítulos • %@"],
        "epub.sending": [.french: "Envoi…", .english: "Sending…", .italian: "Invio…", .spanish: "Enviando…"],
        "epub.sendTo": [.french: "Envoyer sur %@", .english: "Send to %@", .italian: "Invia a %@", .spanish: "Enviar a %@"],
        "epub.reader": [.french: "liseuse", .english: "e-reader", .italian: "e-reader", .spanish: "lector"],
        "epub.preparing": [.french: "Préparation…", .english: "Preparing…", .italian: "Preparazione…", .spanish: "Preparando…"],
        "epub.toKepub": [.french: "Conversion EPUB → KEPUB…", .english: "Converting EPUB → KEPUB…", .italian: "Conversione EPUB → KEPUB…", .spanish: "Convirtiendo EPUB → KEPUB…"],
        "epub.kepubForKobo": [.french: "Conversion KEPUB pour Kobo…", .english: "Converting to KEPUB for Kobo…", .italian: "Conversione KEPUB per Kobo…", .spanish: "Convirtiendo a KEPUB para Kobo…"],
        "portals.loading": [.french: "Chargement %@ · %@…", .english: "Loading %@ · %@…", .italian: "Caricamento %@ · %@…", .spanish: "Cargando %@ · %@…"],
        "panel.select": [.french: "Sélectionner", .english: "Select", .italian: "Seleziona", .spanish: "Seleccionar"],
        "panel.choose": [.french: "Choisir", .english: "Choose", .italian: "Scegli", .spanish: "Elegir"],
        "panel.chooseFolder": [.french: "Choisir le dossier", .english: "Choose folder", .italian: "Scegli cartella", .spanish: "Elegir carpeta"],
        "panel.addToQueue": [.french: "Ajouter à la file", .english: "Add to queue", .italian: "Aggiungi alla coda", .spanish: "Añadir a la cola"],
        "toast.copied": [.french: "%@ copié", .english: "%@ copied", .italian: "%@ copiato", .spanish: "%@ copiado"],
        "toast.noClient": [.french: "Aucun client externe : magnet copié", .english: "No external client: magnet copied", .italian: "Nessun client esterno: magnet copiato", .spanish: "Sin cliente externo: magnet copiado"],
        "toast.downloadStarted": [.french: "Téléchargement lancé", .english: "Download started", .italian: "Download avviato", .spanish: "Descarga iniciada"],
        "toast.downloadFailed": [.french: "Impossible de démarrer le téléchargement", .english: "Could not start the download", .italian: "Impossibile avviare il download", .spanish: "No se pudo iniciar la descarga"],
        "toast.noTrailer": [.french: "Bande-annonce introuvable", .english: "Trailer not found", .italian: "Trailer non trovato", .spanish: "Tráiler no encontrado"],
        "toast.mkvAdded.one": [.french: "%d fichier MKV ajouté", .english: "%d MKV file added", .italian: "%d file MKV aggiunto", .spanish: "%d archivo MKV añadido"],
        "toast.mkvAdded.many": [.french: "%d fichiers MKV ajoutés", .english: "%d MKV files added", .italian: "%d file MKV aggiunti", .spanish: "%d archivos MKV añadidos"],
        "toast.mkvDone.one": [.french: "%d fichier converti en MP4", .english: "%d file converted to MP4", .italian: "%d file convertito in MP4", .spanish: "%d archivo convertido a MP4"],
        "toast.mkvDone.many": [.french: "%d fichiers convertis en MP4", .english: "%d files converted to MP4", .italian: "%d file convertiti in MP4", .spanish: "%d archivos convertidos a MP4"],
        "toast.fileReady": [.french: "Fichier prêt : %@", .english: "File ready: %@", .italian: "File pronto: %@", .spanish: "Archivo listo: %@"],
        "toast.sent": [.french: "Envoyé sur %@", .english: "Sent to %@", .italian: "Inviato a %@", .spanish: "Enviado a %@"],
        "toast.sentMany": [.french: "%d fichiers envoyés sur %@", .english: "%d files sent to %@", .italian: "%d file inviati a %@", .spanish: "%d archivos enviados a %@"],
        "toast.magnetAdded": [.french: "Lien magnet ajouté aux téléchargements", .english: "Magnet link added to downloads", .italian: "Link magnet aggiunto ai download", .spanish: "Enlace magnet añadido a las descargas"],
        "toast.magnetFailed": [.french: "Impossible d'ajouter le magnet", .english: "Could not add the magnet", .italian: "Impossibile aggiungere il magnet", .spanish: "No se pudo añadir el magnet"],
        "toast.torrentAdded": [.french: "Fichier .torrent ajouté aux téléchargements", .english: ".torrent file added to downloads", .italian: "File .torrent aggiunto ai download", .spanish: "Archivo .torrent añadido a las descargas"],
        "toast.torrentFailed": [.french: "Impossible de lire le fichier .torrent", .english: "Could not read the .torrent file", .italian: "Impossibile leggere il file .torrent", .spanish: "No se pudo leer el archivo .torrent"],
        "toast.badMagnet": [.french: "Lien magnet invalide", .english: "Invalid magnet link", .italian: "Link magnet non valido", .spanish: "Enlace magnet no válido"],
        "toast.openedIn": [.french: "Magnet ouvert dans %@", .english: "Magnet opened in %@", .italian: "Magnet aperto in %@", .spanish: "Magnet abierto en %@"],
        "ereader.noTarget": [.french: "Aucune liseuse ou dossier cible sélectionné.", .english: "No e-reader or target folder selected.", .italian: "Nessun e-reader o cartella di destinazione selezionati.", .spanish: "No hay lector ni carpeta de destino seleccionados."],
        "ereader.sizeMismatch": [.french: "Taille copiée incohérente sur la liseuse", .english: "The copied size on the e-reader does not match", .italian: "La dimensione copiata sull'e-reader non corrisponde", .spanish: "El tamaño copiado en el lector no coincide"],
        "engine.missing": [.french: "Moteur Transmission introuvable", .english: "Transmission engine not found", .italian: "Motore Transmission non trovato", .spanish: "Motor Transmission no encontrado"],
        "engine.noAnswer": [.french: "Le moteur Transmission n'a pas répondu", .english: "The Transmission engine did not respond", .italian: "Il motore Transmission non ha risposto", .spanish: "El motor Transmission no respondió"],
        "engine.updateFailed": [.french: "Échec de la mise à jour du moteur Transmission", .english: "Transmission engine update failed", .italian: "Aggiornamento del motore Transmission non riuscito", .spanish: "Error al actualizar el motor Transmission"],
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
        "settings.display": [.french: "Affichage", .english: "Display", .italian: "Aspetto", .spanish: "Visualización"],
        "settings.legibleFont": [.french: "Police très lisible", .english: "Highly legible font", .italian: "Carattere ad alta leggibilità", .spanish: "Fuente de alta legibilidad"],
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
