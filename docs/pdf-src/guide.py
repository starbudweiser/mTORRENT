"""mTORRENT, document « Guide » (FR | EN)."""
from socle_pdf import *

d = Doc("guide", ("Guide de l'utilisateur", "User guide"), "cover-guide.jpg")
d.cover(("Chercher sur plusieurs sources, télécharger avec Transmission, puis convertir, sous-titrer ou envoyer sur la liseuse.",
         "Search several sources, download with Transmission, then convert, subtitle or send to your e-reader."))
d.toc()

S1 = ("Démarrer", "Start")
d.opener("1", ("Prise en main", "Getting started"),
         ("Une recherche, une seule liste, et le moteur de téléchargement est déjà dans l'appli.",
          "One search, one list, and the download engine is already inside the app."), "start.jpg", S1)

d.add(title(("Installation", "Installation"), ("En quatre étapes", "In four steps")) +
      cards([("1 · Télécharger", "Prenez le fichier <code>.zip</code> de la dernière version sur GitHub (page « Releases »).", "1 · Download", "Take the latest <code>.zip</code> from GitHub (“Releases” page)."),
             ("2 · Installer", "Décompressez, puis glissez <b>mTORRENT</b> dans Applications.", "2 · Install", "Unzip, then drag <b>mTORRENT</b> into Applications."),
             ("3 · Chercher", "Tapez un titre ou un mot-clé, puis Entrée.", "3 · Search", "Type a title or a keyword, then press Return."),
             ("4 · Télécharger", "Choisissez une ligne et cliquez sur <b>Télécharger</b>.", "4 · Download", "Pick a row and click <b>Download</b>.")]) +
      table((["Il vous faut", "Détail"], ["You need", "Detail"]),
            [(["Un Mac", "Apple Silicon, macOS 27 ou plus récent pour la version publiée"], ["A Mac", "Apple Silicon, macOS 27 or later for the released build"]),
             (["Moteur", "Transmission, fourni dans l'appli"], ["Engine", "Transmission, shipped inside the app"]),
             (["MKV vers MP4", "ffmpeg installé à part (<code>brew install ffmpeg</code>)"], ["MKV to MP4", "ffmpeg installed separately (<code>brew install ffmpeg</code>)"]),
             (["Langues", "Français, anglais, espagnol, italien"], ["Languages", "French, English, Spanish, Italian"])]),
      S1)

d.add(title(("Fenêtre", "Window"), ("La fenêtre principale", "The main window")) +
      shot_marked("fenetre", [(18.5, 9.3), (19, 17.7), (19, 56), (62.8, 3.9), (98, 7.5), (50, 14.8), (95.5, 47.3), (42, 69), (20.5, 90)],
            [("Recherche et historique.", "Search field and history."),
             ("Sections : films, séries, jeux, livres, Android…", "Sections: movies, TV shows, games, books, Android…"),
             ("Langues et filtres de qualité.", "Language and quality filters."),
             ("Recherches suivies.", "Followed searches."),
             ("Panneau des portails.", "Portals panel."),
             ("Résultats, triables par colonne.", "Results, sortable by column."),
             ("Détails et bouton Télécharger.", "Details and Download button."),
             ("Tiroir des téléchargements.", "Downloads drawer."),
             ("Outils, langue, apparence, réglages.", "Tools, language, appearance, settings.")]),
      S1)

S2 = ("Chercher", "Search")
d.opener("2", ("Chercher", "Searching"),
         ("Les sources sont interrogées ensemble, les doublons fusionnés et les résultats classés.",
          "Sources are queried together, duplicates merged and results ranked."), "search.jpg", S2, right=True)

d.add(title(("Résultats", "Results"), ("Une seule liste", "A single list")) +
      text(["mTORRENT interroge Knaben, Torrent9, The Pirate Bay, YTS, Nyaa, TorrentCSV, TheRARBG, BitSearch, TorrentDownloads, OxTorrent (livres et BD en français), LimeTorrents et BT4G (Android), selon la section choisie.",
            "Un même fichier trouvé à plusieurs endroits n'apparaît qu'une fois, avec ses sources côte à côte. Le tri par défaut suit un score de pertinence ; cliquez sur un en-tête pour trier autrement, puis sur <b>Pertinence</b> pour revenir."],
           ["mTORRENT queries Knaben, Torrent9, The Pirate Bay, YTS, Nyaa, TorrentCSV, TheRARBG, BitSearch, TorrentDownloads, OxTorrent (French books and comics), LimeTorrents and BT4G (Android), depending on the section.",
            "A file found in several places appears once, with its sources side by side. The default order follows a relevance score; click a column header to sort differently, then <b>Relevance</b> to go back."], tags=True) +
      table((["Filtre", "Effet"], ["Filter", "Effect"]),
            [(["Français, Anglais", "garde la langue choisie ; Français relance aussi la recherche"], ["French, English", "keeps the chosen language; French also runs the search again"]),
             (["2160p, 1080p, HEVC", "films et séries"], ["2160p, 1080p, HEVC", "movies and TV shows"]),
             (["EPUB, PDF, BD, Audio", "section Livres, BD & Audio"], ["EPUB, PDF, Comics, Audio", "Books, Comics & Audio section"]),
             (["Vérifiés", "sources signalées comme vérifiées"], ["Verified", "sources marked as verified"])]),
      S2)

d.add(title(("Portails", "Portals"), ("Parcourir sans chercher", "Browse without searching")) +
      shot("portails", ("Le panneau liste les fichiers d'un portail et d'une catégorie, sans mot-clé.",
                        "The panel lists the files of one portal and category, with no keyword."), width="125mm") +
      bullets([("Chaque portail propose les catégories qu'il sait fournir ; <b>Plus de fichiers</b> charge la suite.", "Each portal offers the categories it can provide; <b>Load more</b> fetches the next page."),
               ("Un clic droit sur une ligne permet de l'inspecter, de copier son magnet ou de la télécharger.", "Right-click a row to inspect it, copy its magnet or download it.")]),
      S2)

d.add(title(("Bandes-annonces", "Trailers"), ("Et contrôle des sources", "And source check")) +
      shot_side("sources", *("<p>Sur un film ou une série, le menu du clic droit ouvre la bande-annonce dans l'appli. La version française ou sous-titrée est préférée.</p><p><b>Vérifier les sources</b>, en bas à gauche, interroge chaque fournisseur et affiche son temps de réponse ou son erreur. Utile quand une recherche revient vide.</p>",
                             "<p>On a movie or a TV show, the right-click menu opens the trailer inside the app. A French or French-subtitled version is preferred.</p><p><b>Check sources</b>, bottom left, queries each provider and shows its response time or error. Handy when a search comes back empty.</p>"), width="56mm"),
      S2)

S3 = ("Télécharger", "Download")
d.opener("3", ("Télécharger", "Downloading"),
         ("Suivre l'avancement, choisir les fichiers, limiter les débits et garder de la place sur le disque.",
          "Follow progress, pick the files, limit speeds and keep room on the disk."), "download.jpg", S3)

d.add(title(("Téléchargements", "Downloads"), ("Le tiroir", "The drawer")) +
      bullets([("<b>Télécharger</b> ouvre le tiroir : avancement, débits et pairs de chaque fichier.", "<b>Download</b> opens the drawer: progress, speeds and peers for each item."),
               ("Pause, reprise, affichage dans le Finder, retrait de la liste.", "Pause, resume, show in Finder, remove from the list."),
               ("<b>Supprimer avec les fichiers…</b> (clic droit) demande confirmation et met les fichiers à la corbeille.", "<b>Delete with files…</b> (right-click) asks for confirmation and moves the files to the Trash."),
               ("Le bouton dossier, en haut du tiroir, change la destination. Par défaut : Téléchargements.", "The folder button at the top of the drawer changes the destination. Default: Downloads."),
               ("Une alerte prévient quand le disque n'a pas assez de place.", "An alert warns you when the disk is too full."),
               ("Fermer la fenêtre ne quitte pas l'appli : les téléchargements continuent, le Dock la rouvre.", "Closing the window does not quit the app: downloads continue, and the Dock reopens it.")]) +
      note(("Les liens <code>magnet:</code> et les fichiers <code>.torrent</code> ouverts avec mTORRENT arrivent directement dans la liste.",
            "<code>magnet:</code> links and <code>.torrent</code> files opened with mTORRENT go straight to the list.")),
      S3)

d.add(title(("Fichiers", "Files"), ("Ne prendre que ce qu'il faut", "Take only what you need")) +
      shot("fichiers", ("Cochez les fichiers voulus, puis Appliquer. La taille retenue s'affiche en bas.",
                        "Tick the files you want, then Apply. The selected size is shown at the bottom."), width="105mm") +
      note(("La liste d'un magnet arrive après quelques secondes.", "The file list of a magnet link takes a few seconds to arrive.")),
      S3)

S4 = ("Automatiser", "Automate")
d.opener("4", ("Suivre et automatiser", "Follow and automate"),
         ("Une recherche suivie guette les nouveautés ; la fin d'un téléchargement peut lancer la suite.",
          "A followed search watches for new items; a finished download can start the next task."), "follow.jpg", S4, right=True)

d.add(title(("Veille", "Watch"), ("Recherches suivies", "Followed searches")) +
      shot("suivies", ("La cloche ouvre la liste. « Suivre » ajoute la recherche en cours avec sa section et ses filtres.",
                       "The bell opens the list. “Follow” adds the current search with its section and filters."), width="105mm") +
      bullets([("Elles sont relancées toutes les deux heures tant que mTORRENT est ouvert.", "They run again every two hours while mTORRENT is open."),
               ("Pour une série, chaque nouvel épisode n'est signalé qu'une fois.", "For a series, each new episode is reported once."),
               ("Avec <b>Télécharger seul</b>, trois fichiers au plus partent à chaque passage.", "With <b>Auto-download</b>, at most three files start on each pass.")]),
      S4)

d.add(title(("Réglages", "Settings"), ("Débits, partage, suite", "Speeds, seeding, follow-up")) +
      shot_side("reglages", *("<p><b>Affichage</b> : police très lisible et taille du texte.</p><p><b>Téléchargements</b> : débit de réception et d'envoi, arrêt du partage à un ratio ou après une inactivité.</p><p><b>À la fin d'un téléchargement</b> : convertir les MKV en MP4 (les originaux restent) et envoyer les livres et BD sur la Kobo dès qu'elle est branchée.</p><p><b>Mises à jour</b> : recherche quotidienne sur GitHub, installation automatique désactivable, jamais pendant un traitement.</p><p>Une notification annonce la fin de chaque téléchargement.</p>",
                              "<p><b>Display</b>: highly legible font and text size.</p><p><b>Downloads</b>: download and upload speed, stop seeding at a ratio or after being idle.</p><p><b>When a download finishes</b>: convert MKV files to MP4 (originals stay) and send books and comics to the Kobo once it is connected.</p><p><b>Updates</b>: daily check on GitHub, automatic installation can be turned off, never during a task.</p><p>A notification announces each finished download.</p>"), width="58mm"),
      S4)

S5 = ("Outils", "Tools")
d.opener("5", ("Convertir et sous-titrer", "Convert and subtitle"),
         ("De la vidéo pour l'Apple TV ou le Mac, des livres pour la liseuse, des sous-titres dans vos langues.",
          "Video for Apple TV or Mac, books for the e-reader, subtitles in your languages."), "convert.jpg", S5)

d.add(title(("Vidéo", "Video"), ("MKV vers MP4", "MKV to MP4")) +
      shot("mkv", ("Une file d'attente par lots : glissez des fichiers ou des dossiers.", "A batch queue: drop files or folders."), width="95mm") +
      table((["Mode", "Ce qu'il fait"], ["Mode", "What it does"]),
            [(["Rapide (Remux)", "copie la vidéo et l'audio sans ré-encoder quand le MP4 les accepte"], ["Fast (Remux)", "copies video and audio without re-encoding when MP4 accepts them"]),
             (["Compatibilité max", "garde la vidéo H.264 ou HEVC, convertit l'audio en AAC stéréo"], ["Max compatibility", "keeps H.264 or HEVC video, converts audio to stereo AAC"])]),
      S5)

d.add(title(("Livres", "Books"), ("EPUB et Kobo", "EPUB and Kobo")) +
      shot_side("epub", *("<p><b>→ EPUB</b> accepte les BD (CBZ, CBR, CB7, CBT, PDF, dossier d'images) et les livres (PDF, TXT, MD, HTML, RTF, DOCX, FB2).</p><p>Renseignez le titre et l'auteur, choisissez la mise en page. L'option e-ink passe en niveaux de gris, et KEPUB est le format conseillé pour Kobo.</p><p>Une Kobo branchée en USB est reconnue : un bouton envoie le livre, avec éjection en option. Un dossier de destination peut remplacer la liseuse.</p>",
                          "<p><b>→ EPUB</b> accepts comics (CBZ, CBR, CB7, CBT, PDF, image folder) and books (PDF, TXT, MD, HTML, RTF, DOCX, FB2).</p><p>Fill in the title and author and choose the layout. The e-ink option switches to grayscale, and KEPUB is the recommended format for Kobo.</p><p>A Kobo connected over USB is detected: one button sends the book, with optional eject. A target folder can stand in for the reader.</p>"), width="60mm"),
      S5)

d.add(title(("Sous-titres", "Subtitles"), ("Depuis OpenSubtitles", "From OpenSubtitles")) +
      steps([("Sur un téléchargement qui contient une vidéo, cliquez sur <b>CC</b>.", "On a download that contains a video, click <b>CC</b>."),
             ("Choisissez l'épisode, ou tous les épisodes, puis les langues.", "Choose one episode, or all of them, then the languages."),
             ("Cochez les propositions. « Correspond au fichier » signale celles faites pour votre version.", "Tick the proposals. “Matches the file” marks the ones made for your release."),
             ("Cliquez sur <b>Télécharger</b> : les fichiers <code>.srt</code> sont enregistrés à côté de la vidéo, sous le même nom.", "Click <b>Download</b>: the <code>.srt</code> files are saved next to the video, under the same name.")]),
      S5)

d.chapter("6", ("Licence et soutien", "License and support"))
d.add(title(("Licence et soutien", "License and support"), ("Libre et gratuit", "Free and open source")) +
      identity("mTORRENT fait partie du DESKTOP MAC TOOLKIT.", "mTORRENT is part of the DESKTOP MAC TOOLKIT.") +
      text(["Licence <b>MIT</b>, en l'état et sans garantie. Portage en Swift de <b>tork</b> (melqtx, MIT). L'appli embarque Transmission (GPL) et kepubify (MIT), sans lien avec leurs auteurs.",
            "Vous êtes responsable de ce que vous téléchargez et du respect des droits d'auteur. Les captures montrent des données fictives autour de distributions Linux et de contenus libres."],
           ["<b>MIT</b> license, as is and without warranty. Swift port of <b>tork</b> (melqtx, MIT). The app includes Transmission (GPL) and kepubify (MIT) and is not affiliated with their authors.",
            "You are responsible for what you download and for respecting copyright. The screenshots show made-up data about Linux distributions and free content."], tags=True) +
      note(("<b>♥ Soutenir le projet</b> : facultatif. github.com/sponsors/starbudweiser", "<b>♥ Support the project</b>: optional. github.com/sponsors/starbudweiser")) +
      stats([("12", ("sources", "sources")), ("4", ("langues", "languages")), ("1.2.5", ("version décrite ici", "version described here"))]),
      ("Licence", "License"))
