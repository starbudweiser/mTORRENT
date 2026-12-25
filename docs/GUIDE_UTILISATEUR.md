# mTORRENT : guide utilisateur

Version 1.2.5 · Mac Apple Silicon, macOS 27 ou plus récent · DESKTOP MAC TOOLKIT

mTORRENT cherche des torrents sur plusieurs sources et les télécharge avec Transmission, fourni dans l'appli. Vous êtes responsable de ce que vous téléchargez et du respect des droits d'auteur. Les captures montrent des données fictives.

## Installer

1. Téléchargez le zip de la [dernière version](https://github.com/starbudweiser/mTORRENT/releases/latest).
2. Décompressez-le et glissez mTORRENT dans Applications.

La conversion MKV vers MP4 demande ffmpeg (`brew install ffmpeg`).

## La fenêtre

![Fenêtre principale](img/fenetre-fr.png)

À gauche : la recherche et son historique, les sections (dont Android), les langues, les filtres, puis les outils, la langue de l'interface, l'apparence (sombre, sable, auto) et les réglages. En haut : les recherches suivies (cloche), les téléchargements et les portails. À droite : les détails de la ligne choisie.

![Accueil](img/accueil-fr.png)

## Chercher

Tapez un titre ou un mot-clé, puis Entrée. Selon la section, mTORRENT interroge Knaben, Torrent9, The Pirate Bay, YTS, Nyaa, TorrentCSV, TheRARBG, BitSearch, TorrentDownloads, OxTorrent (livres et BD en français), LimeTorrents et BT4G (Android). Les doublons sont fusionnés.

- Cliquez sur un en-tête pour trier ; « Pertinence » rétablit l'ordre d'origine.
- Filtres : Français ou Anglais, 2160p, 1080p, HEVC, Vérifiés ; EPUB, PDF, BD et Audio pour les livres.
- Clic droit : télécharger, voir la bande-annonce (version française ou sous-titrée préférée), ouvrir dans un autre client, copier le magnet ou l'InfoHash.

### Portails

![Portails](img/portails-fr.png)

Le panneau Portails parcourt un portail et une catégorie sans mot-clé. « Plus de fichiers » charge la suite.

### Vérifier les sources

![État des sources](img/sources-fr.png)

Chaque fournisseur est interrogé ; son temps de réponse ou son erreur s'affiche.

## Télécharger

Choisissez une ligne, puis « Télécharger ». Le tiroir montre l'avancement, les débits et les pairs. Vous pouvez mettre en pause, afficher dans le Finder ou retirer de la liste. « Supprimer avec les fichiers… » demande confirmation et met les fichiers à la corbeille.

- Destination : le bouton dossier du tiroir (Téléchargements par défaut).
- Une alerte prévient quand la place manque sur le disque.
- Fermer la fenêtre ne quitte pas l'appli.
- Les liens `magnet:` et les fichiers `.torrent` ouverts avec mTORRENT rejoignent la liste.

### Choisir les fichiers

![Choix des fichiers](img/fichiers-fr.png)

## Recherches suivies

![Recherches suivies](img/suivies-fr.png)

« Suivre » enregistre la recherche avec sa section et ses filtres. Elle est relancée toutes les deux heures tant que l'appli est ouverte. Pour une série, chaque nouvel épisode est signalé une fois. Avec « Télécharger seul », trois fichiers au plus partent à chaque passage.

## Réglages

![Réglages](img/reglages-fr.png)

- Police très lisible et taille du texte.
- Débits de réception et d'envoi, arrêt du partage à un ratio ou après une inactivité.
- À la fin d'un téléchargement : convertir les MKV (les originaux restent), envoyer les livres et BD sur la Kobo dès qu'elle est branchée.
- Mises à jour : recherche quotidienne, installation automatique désactivable, jamais pendant un traitement.

## MKV vers MP4

![Convertisseur MKV](img/mkv-fr.png)

Glissez des fichiers ou des dossiers. « Rapide » copie la vidéo et l'audio sans ré-encoder quand le MP4 les accepte. « Compatibilité max » convertit l'audio en AAC stéréo. Les sous-titres texte peuvent être conservés. Vous choisissez le dossier de sortie et la suppression des sources.

## Livres, BD et Kobo

![Convertisseur EPUB](img/epub-fr.png)

« → EPUB » accepte CBZ, CBR, CB7, CBT, PDF et dossiers d'images pour les BD ; PDF, TXT, MD, HTML, RTF, DOCX et FB2 pour les livres. Une Kobo branchée en USB est reconnue. KEPUB est le format conseillé, avec éjection en option. Un dossier de destination peut remplacer la liseuse.

## Sous-titres

Sur un téléchargement contenant une vidéo, cliquez sur « CC », choisissez les langues et les propositions d'OpenSubtitles, puis « Télécharger ». Les fichiers `.srt` sont enregistrés à côté de la vidéo sous le même nom.

## Licence

MIT, sans garantie. Portage de [tork](https://github.com/melqtx/tork) (melqtx). Composants embarqués : voir `THIRD_PARTY.md`.
