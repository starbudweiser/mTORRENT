"""mTORRENT, document « Présentation » (FR | EN)."""
from socle_pdf import *

d = Doc("presentation", ("Présentation", "Overview"), "cover-presentation.jpg")
d.cover(("Une appli macOS qui cherche des torrents sur plusieurs sources et les télécharge avec Transmission.",
         "A macOS app that searches several sources for torrents and downloads them with Transmission."))
d.toc()

P = ("Présentation", "Overview")
d.opener("1", ("Ce que fait l'appli", "What the app does"),
         ("Chercher, télécharger, puis préparer les fichiers pour les regarder ou les lire.",
          "Search, download, then get the files ready to watch or read."), "search.jpg", P)

d.add(title(("Présentation", "Overview"), ("Quatre points forts", "Four strong points")) +
      cards([("Plusieurs sources à la fois", "Douze sources interrogées ensemble, doublons fusionnés, résultats classés.", "Several sources at once", "Twelve sources queried together, duplicates merged, results ranked."),
             ("Moteur inclus", "Transmission est dans l'appli : choix des fichiers, limites de débit et de partage.", "Engine included", "Transmission is inside the app: file selection, speed and seeding limits."),
             ("Suivi", "Les recherches suivies préviennent des nouveaux épisodes, ou les téléchargent.", "Following", "Followed searches report new episodes, or download them."),
             ("La suite est prévue", "Sous-titres, MKV vers MP4, livres et BD en EPUB pour la Kobo.", "What comes next", "Subtitles, MKV to MP4, books and comics to EPUB for Kobo.")]),
      P)

d.add(title(("Fenêtre", "Window"), ("Résultats et téléchargements", "Results and downloads")) +
      shot("fenetre", ("À gauche les sections et les filtres, au centre les résultats, en bas les téléchargements.",
                       "Sections and filters on the left, results in the middle, downloads at the bottom."), width="118mm"),
      P)

S2 = ("Outils", "Tools")
d.opener("2", ("Après le téléchargement", "After the download"),
         ("Les conversions se font dans la même fenêtre.", "Conversions happen in the same window."), "convert.jpg", S2, right=True)

d.add(title(("Outils", "Tools"), ("Vidéo et livres", "Video and books")) +
      shot_side("epub", *("<p><b>→ EPUB</b> prépare un livre ou une BD et l'envoie sur une Kobo branchée en USB.</p><p><b>MKV → MP4</b> traite une file entière, sans ré-encoder la vidéo quand c'est possible (ffmpeg à installer).</p><p>Ces deux étapes peuvent se lancer seules à la fin d'un téléchargement.</p>",
                          "<p><b>→ EPUB</b> prepares a book or comic and sends it to a Kobo connected over USB.</p><p><b>MKV → MP4</b> works through a whole queue without re-encoding video when possible (ffmpeg required).</p><p>Both steps can start on their own when a download finishes.</p>"), width="60mm") +
      identity("mTORRENT fait partie du DESKTOP MAC TOOLKIT. Libre et gratuit, licence MIT. Apple Silicon, macOS 27 ou plus. Français, anglais, espagnol, italien.",
               "mTORRENT is part of the DESKTOP MAC TOOLKIT. Free and open source, MIT license. Apple Silicon, macOS 27 or later. English, French, Spanish, Italian.") +
      note(("Vous êtes responsable de ce que vous téléchargez et du respect des droits d'auteur.", "You are responsible for what you download and for respecting copyright.")),
      S2)
