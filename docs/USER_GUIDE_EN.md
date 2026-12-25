# mTORRENT: user guide

Version 1.2.5 · Apple Silicon Mac, macOS 27 or later · DESKTOP MAC TOOLKIT

mTORRENT searches several sources for torrents and downloads them with Transmission, which ships inside the app. You are responsible for what you download and for respecting copyright. The screenshots show made-up data.

## Install

1. Download the zip from the [latest release](https://github.com/starbudweiser/mTORRENT/releases/latest).
2. Unzip it and drag mTORRENT into Applications.

MKV to MP4 conversion needs ffmpeg (`brew install ffmpeg`).

## The window

![Main window](img/fenetre-en.png)

On the left: search and its history, sections (including Android), languages, filters, then tools, interface language, appearance (dark, sand, auto) and settings. At the top: followed searches (bell), downloads and portals. On the right: details of the selected row.

![Start screen](img/accueil-en.png)

## Search

Type a title or keyword and press Return. Depending on the section, mTORRENT queries Knaben, Torrent9, The Pirate Bay, YTS, Nyaa, TorrentCSV, TheRARBG, BitSearch, TorrentDownloads, OxTorrent (French books and comics), LimeTorrents and BT4G (Android). Duplicates are merged.

- Click a column header to sort; "Relevance" restores the original order.
- Filters: French or English, 2160p, 1080p, HEVC, Verified; EPUB, PDF, Comics and Audio for books.
- Right-click: download, watch the trailer (a French or French-subtitled version is preferred), open in another client, copy the magnet or InfoHash.

### Portals

![Portals](img/portails-en.png)

The Portals panel browses one portal and category without a keyword. "Load more" fetches the next page.

### Check sources

![Source status](img/sources-en.png)

Each provider is queried and shows its response time or error.

## Download

Select a row and click "Download". The drawer shows progress, speeds and peers. You can pause, show in Finder or remove from the list. "Delete with files…" asks for confirmation and moves the files to the Trash.

- Destination: the folder button in the drawer (Downloads by default).
- An alert warns you when the disk is too full.
- Closing the window does not quit the app.
- `magnet:` links and `.torrent` files opened with mTORRENT join the list.

### Choose files

![File selection](img/fichiers-en.png)

## Followed searches

![Followed searches](img/suivies-en.png)

"Follow" saves the search with its section and filters. It runs again every two hours while the app is open. For a series, each new episode is reported once. With "Auto-download", at most three files start on each pass.

## Settings

![Settings](img/reglages-en.png)

- Highly legible font and text size.
- Download and upload speed, stop seeding at a ratio or after being idle.
- When a download finishes: convert MKV files (originals stay), send books and comics to the Kobo once it is connected.
- Updates: daily check, automatic installation can be turned off, never during a task.

## MKV to MP4

![MKV converter](img/mkv-en.png)

Drop files or folders. "Fast" copies video and audio without re-encoding when MP4 accepts them. "Max compatibility" converts audio to stereo AAC. Text subtitles can be kept. You choose the output folder and whether sources are deleted.

## Books, comics and Kobo

![EPUB converter](img/epub-en.png)

"→ EPUB" accepts CBZ, CBR, CB7, CBT, PDF and image folders for comics; PDF, TXT, MD, HTML, RTF, DOCX and FB2 for books. A Kobo connected over USB is detected. KEPUB is the recommended format, with optional eject. A target folder can stand in for the reader.

## Subtitles

On a download containing a video, click "CC", choose the languages and the OpenSubtitles proposals, then "Download". The `.srt` files are saved next to the video under the same name.

## License

MIT, no warranty. Port of [tork](https://github.com/melqtx/tork) (melqtx). Bundled components: see `THIRD_PARTY.md`.
