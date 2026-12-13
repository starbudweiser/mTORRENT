# mTORRENT

A native macOS app that searches several torrent sources and downloads with Transmission.

## About

mTORRENT is part of the DESKTOP MAC TOOLKIT. It searches Knaben, Torrent9, The Pirate Bay, YTS, Nyaa, TorrentCSV, TheRARBG, BitSearch, TorrentDownloads, OxTorrent (French books and comics), LimeTorrents, BT4G and Rutor (Android), merges duplicate results and downloads them with a bundled Transmission engine. It can fetch subtitles from OpenSubtitles for a downloaded film or series, in the languages you pick. It has an Android (APK) section, lets you pick the files inside a torrent and set speed and seeding limits, follows series for new episodes and notifies you when a download ends. It can then convert MKV files or send books to a Kobo on its own. It also plays trailers, converts MKV files to MP4 (ffmpeg required), converts books to EPUB or KEPUB and sends them to a Kobo e-reader. The interface is available in French, English, Spanish and Italian.

Requires a Mac with Apple Silicon. Written in Swift 6 and SwiftUI.

Authors: Starbudweiser & Claude Code (Anthropic). MIT License, © 2026 Starbudweiser. Ported from [tork](https://github.com/melqtx/tork) by melqtx; bundled components are listed in [THIRD_PARTY.md](THIRD_PARTY.md). Provided as is, without warranty. You are responsible for what you download and for respecting copyright. The same information is in the app menu, *About mTORRENT*.

## Install

Download the zip from the [latest release](https://github.com/starbudweiser/mTORRENT/releases/latest), unzip it and move mTORRENT to your Applications folder. The app is signed and notarized. This build needs macOS 27 or later. It checks for updates once a day; automatic installation can be turned off in Settings.

## Français

mTORRENT fait partie du DESKTOP MAC TOOLKIT. L'appli cherche sur Knaben, Torrent9, The Pirate Bay, YTS, Nyaa, TorrentCSV, TheRARBG, BitSearch, TorrentDownloads, OxTorrent (livres et BD en français), LimeTorrents, BT4G et Rutor (Android), fusionne les doublons et télécharge avec le moteur Transmission embarqué. Elle va chercher sur OpenSubtitles les sous-titres d'un film ou d'une série téléchargés, dans les langues choisies. Elle a une section Android (APK), permet de choisir les fichiers d'un torrent et de limiter les débits et le partage, suit les séries pour les nouveaux épisodes et prévient à la fin d'un téléchargement. Elle peut alors convertir les MKV ou envoyer les livres sur une Kobo sans intervention. Elle lit aussi les bandes-annonces, convertit les MKV en MP4 (ffmpeg nécessaire), convertit les livres en EPUB ou KEPUB et les envoie sur une liseuse Kobo. L'interface existe en français, anglais, espagnol et italien.

Il faut un Mac Apple Silicon sous macOS 27 ou plus récent. Téléchargez le zip de la [dernière version](https://github.com/starbudweiser/mTORRENT/releases/latest) : l'appli est signée et notarisée, cherche les mises à jour une fois par jour et les installe sauf si vous le désactivez dans les réglages. Vous êtes responsable de ce que vous téléchargez et du respect des droits d'auteur.

Pour compiler depuis les sources (Swift 6, `transmission-cli` et `kepubify` installés avec Homebrew) :

```sh
./build.sh          # version installée
DEV=1 ./build.sh    # version de développement
```

## Support / Soutenir

[♥ Soutenir le projet](https://github.com/sponsors/starbudweiser)
