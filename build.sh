#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
SCRATCH_DIR="/tmp/mtorrent-swift-build"
CACHE_DIR="/tmp/swift-cache"
# APP_DEST et VERSION sont surchargés par release.sh.
# DEV=1 : édition de développement (« mTORRENT Dev.app » dans le projet : identifiant, moteur, port et dossiers séparés).
if [[ -n "${DEV:-}" ]]; then
  APP_NAME="mTORRENT Dev"; BUNDLE_ID="fr.stephan.mtorrent.dev"
  APP_DEST="${APP_DEST:-$PROJECT_DIR/mTORRENT Dev.app}"; NO_REGISTER=1
else
  APP_NAME="mTORRENT"; BUNDLE_ID="fr.stephan.mtorrent"
  APP_DEST="${APP_DEST:-$HOME/Applications/Applications Personnelles/mTORRENT.app}"
fi
VERSION="${VERSION:-1.2.4}"
TOOLS="/Volumes/OWC 6To/TAF/DEV/_TOOLS"

mkdir -p "$CACHE_DIR"

TMPDIR=/tmp CLANG_MODULE_CACHE_PATH="$CACHE_DIR" SWIFT_MODULECACHE_PATH="$CACHE_DIR" \
  swift build -c release --product TorkApp --package-path "$PROJECT_DIR" --scratch-path "$SCRATCH_DIR" --disable-sandbox --build-system native

TMPDIR=/tmp CLANG_MODULE_CACHE_PATH="$CACHE_DIR" SWIFT_MODULECACHE_PATH="$CACHE_DIR" \
  swift build -c release --product tork --package-path "$PROJECT_DIR" --scratch-path "$SCRATCH_DIR" --disable-sandbox --build-system native

if [[ -z "${DEV:-}" ]]; then
mkdir -p "$PROJECT_DIR/bin"
cp "$SCRATCH_DIR/arm64-apple-macosx/release/tork" "$PROJECT_DIR/bin/tork"
chmod +x "$PROJECT_DIR/bin/tork"
fi

mkdir -p "$APP_DEST/Contents/MacOS" "$APP_DEST/Contents/Resources"
# Nouvel inode : ne pas écraser le binaire d'une instance ouverte.
rm -f "$APP_DEST/Contents/MacOS/mTORRENT"
cp "$SCRATCH_DIR/arm64-apple-macosx/release/TorkApp" "$APP_DEST/Contents/MacOS/mTORRENT"
chmod +x "$APP_DEST/Contents/MacOS/mTORRENT"

if [[ -z "${DEV:-}" ]] && command -v brew >/dev/null 2>&1; then
  if HOMEBREW_NO_AUTO_UPDATE=1 brew outdated --quiet transmission-cli | grep -q "transmission-cli"; then
    HOMEBREW_NO_AUTO_UPDATE=1 brew upgrade transmission-cli
  fi
fi

if [[ -x "/opt/homebrew/opt/transmission-cli/bin/transmission-daemon" ]]; then
  rm -f "$APP_DEST/Contents/MacOS/transmission-daemon"
  cp "/opt/homebrew/opt/transmission-cli/bin/transmission-daemon" "$APP_DEST/Contents/MacOS/transmission-daemon"
  chmod 755 "$APP_DEST/Contents/MacOS/transmission-daemon"
fi

if [[ -x "/opt/homebrew/bin/kepubify" ]]; then
  rm -f "$APP_DEST/Contents/Resources/kepubify"
  cp "/opt/homebrew/bin/kepubify" "$APP_DEST/Contents/Resources/kepubify"
  chmod 755 "$APP_DEST/Contents/Resources/kepubify"
fi

if [[ -f "$PROJECT_DIR/assets/AppIcon.icns" ]]; then
  cp "$PROJECT_DIR/assets/AppIcon.icns" "$APP_DEST/Contents/Resources/AppIcon.icns"
fi

cat > "$APP_DEST/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key>
	<string>fr</string>
	<key>CFBundleExecutable</key>
	<string>mTORRENT</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>__ID__</string>
	<key>CFBundleInfoDictionaryVersion</key>
	<string>6.0</string>
	<key>CFBundleName</key>
	<string>__NAME__</string>
	<key>CFBundleDisplayName</key>
	<string>__NAME__</string>
	<key>LSMultipleInstancesProhibited</key>
	<true/>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>__VERSION__</string>
	<key>CFBundleVersion</key>
	<string>10</string>
	<key>CFBundleLocalizations</key>
	<array>
		<string>fr</string>
		<string>en</string>
		<string>es</string>
		<string>it</string>
	</array>
	<key>NSHumanReadableCopyright</key>
	<string>© 2026 Starbudweiser. MIT License.</string>
	<key>LSMinimumSystemVersion</key>
	<string>14.0</string>
	<key>NSHighResolutionCapable</key>
	<true/>
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleURLName</key>
			<string>Magnet Link</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>magnet</string>
			</array>
		</dict>
	</array>
	<key>CFBundleDocumentTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeName</key>
			<string>BitTorrent Document</string>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>LSHandlerRank</key>
			<string>Owner</string>
			<key>LSItemContentTypes</key>
			<array>
				<string>org.bittorrent.torrent</string>
			</array>
			<key>CFBundleTypeExtensions</key>
			<array>
				<string>torrent</string>
			</array>
		</dict>
	</array>
	<key>UTImportedTypeDeclarations</key>
	<array>
		<dict>
			<key>UTTypeIdentifier</key>
			<string>org.bittorrent.torrent</string>
			<key>UTTypeDescription</key>
			<string>BitTorrent Document</string>
			<key>UTTypeConformsTo</key>
			<array>
				<string>public.data</string>
			</array>
			<key>UTTypeTagSpecification</key>
			<dict>
				<key>public.filename-extension</key>
				<array>
					<string>torrent</string>
				</array>
				<key>public.mime-type</key>
				<array>
					<string>application/x-bittorrent</string>
				</array>
			</dict>
		</dict>
	</array>
</dict>
</plist>
PLIST

sed -i '' -e "s/__VERSION__/$VERSION/" -e "s/__ID__/$BUNDLE_ID/" -e "s/__NAME__/$APP_NAME/" "$APP_DEST/Contents/Info.plist"
# La version de développement ne prend pas les liens magnet ni les fichiers .torrent.
if [[ -n "${DEV:-}" ]]; then
  for key in CFBundleURLTypes CFBundleDocumentTypes UTImportedTypeDeclarations; do
    /usr/libexec/PlistBuddy -c "Delete :$key" "$APP_DEST/Contents/Info.plist"
  done
fi

# Police très lisible (option des réglages).
mkdir -p "$APP_DEST/Contents/Resources/fonts"
cp "$PROJECT_DIR/assets/fonts/"{AtkinsonHyperlegibleNext.ttf,OFL.txt} "$APP_DEST/Contents/Resources/fonts/"

# Licences des composants embarqués.
LICENSES="$APP_DEST/Contents/Resources/Licenses"
rm -rf "$LICENSES"; mkdir -p "$LICENSES"
cp "$PROJECT_DIR/LICENSE" "$PROJECT_DIR/THIRD_PARTY.md" "$LICENSES/"
for formula in transmission-cli libevent miniupnpc libpsl kepubify; do
  for f in /opt/homebrew/opt/$formula/(COPYING|LICENSE|license)*(N); do cp "$f" "$LICENSES/$formula-${f:t}"; done
done

# Bibliothèques Homebrew du moteur : copiées dans l'appli, chemins réécrits (autonome, notarisable).
FRAMEWORKS="$APP_DEST/Contents/Frameworks"
rm -rf "$FRAMEWORKS"
mkdir -p "$FRAMEWORKS"
embed_libs() {
  local bin="$1" dep name
  for dep in $(otool -L "$bin" | awk 'NR>1 && $1 ~ /^\/(opt\/homebrew|usr\/local)\//{print $1}'); do
    name="${dep:t}"
    if [[ ! -f "$FRAMEWORKS/$name" ]]; then
      cp -L "$dep" "$FRAMEWORKS/$name"
      chmod 755 "$FRAMEWORKS/$name"
      install_name_tool -id "@executable_path/../Frameworks/$name" "$FRAMEWORKS/$name" 2>/dev/null
      embed_libs "$FRAMEWORKS/$name"
    fi
    install_name_tool -change "$dep" "@executable_path/../Frameworks/$name" "$bin" 2>/dev/null
  done
}
if [[ -x "$APP_DEST/Contents/MacOS/transmission-daemon" ]]; then
  embed_libs "$APP_DEST/Contents/MacOS/transmission-daemon"
fi

"$TOOLS/sign_app.sh" "$APP_DEST"

LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" && -z "${NO_REGISTER:-}" ]]; then
  "$LSREGISTER" -f "$APP_DEST"
fi

echo "Built and installed: $APP_DEST"
