#!/bin/zsh
# Publie une version de mTORRENT : tests, compilation (arm64), notarisation, zip, release GitHub.
# Usage : VERSION=x.y.z ./release.sh [notes]
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${VERSION:-1.1.0}"
TAG="v$VERSION"
DIST="$PWD/dist"
NOTES="${1:-mTORRENT $VERSION}"
[ -z "$(git status --porcelain)" ] || { echo "Modifications non commitées : commiter avant la release." >&2; exit 1; }
! git rev-parse "$TAG" >/dev/null 2>&1 || { echo "La version $TAG existe déjà (VERSION=x.y.z pour une autre)." >&2; exit 1; }

TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/swift-cache SWIFT_MODULECACHE_PATH=/tmp/swift-cache \
  swift test --scratch-path /tmp/mtorrent-swift-build --disable-sandbox --build-system native

rm -rf "$DIST"; mkdir -p "$DIST/build"
APP_DEST="$DIST/build/mTORRENT.app" VERSION="$VERSION" NO_REGISTER=1 ./build.sh
DIST="$DIST" "/Volumes/OWC 6To/TAF/DEV/_TOOLS/notarize_app.sh" "$DIST/build/mTORRENT.app"
ASSET="mTORRENT-$VERSION-macOS-arm64.zip"
mv "$DIST/mTORRENT.zip" "$DIST/$ASSET"
(cd "$DIST" && shasum -a 256 "$ASSET" > "$ASSET.sha256")

git tag "$TAG" && git push -q origin main "$TAG"
gh release create "$TAG" "$DIST/$ASSET" "$DIST/$ASSET.sha256" --title "mTORRENT $VERSION" --notes "$NOTES"
