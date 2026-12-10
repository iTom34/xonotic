#!/bin/bash
# Build, test and (with --push) publish the Xonotic dedicated server image.
#   ./build.sh                 build + test the version in the VERSION file
#   ./build.sh 0.8.7           build + test another version
#   ./build.sh --push [VER]    same, then push to Docker Hub (what CI does)
# XONOTIC_ZIP=/path/to/xonotic-X.Y.Z.zip skips the 1.2 GB download (still verified).
set -euo pipefail
cd "$(dirname "$0")"

PUSH=false
if [ "${1:-}" = "--push" ]; then PUSH=true; shift; fi
VERSION="${1:-$(cat VERSION)}"
IMAGE="${IMAGE:-itom34/xonotic}"
ZIP="xonotic-${VERSION}.zip"

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid version: '$VERSION'" >&2; exit 1; }

cleanup() { rm -rf Xonotic; [ -n "${XONOTIC_ZIP:-}" ] || rm -f "$ZIP"; }
trap cleanup EXIT
cleanup

if [ -n "${XONOTIC_ZIP:-}" ]; then
    ZIP="$XONOTIC_ZIP"
else
    echo "------ Downloading Xonotic $VERSION"
    curl -fsSL -o "$ZIP" "https://dl.xonotic.org/xonotic-${VERSION}.zip"
fi

echo "------ Verifying checksum"
EXPECTED=$(curl -fsSL "https://dl.xonotic.org/xonotic-${VERSION}.sha512" \
    | awk -v f="xonotic-${VERSION}.zip" '$2 == f {print $1}')
[ -n "$EXPECTED" ] || { echo "No published checksum for xonotic-${VERSION}.zip" >&2; exit 1; }
echo "$EXPECTED  $ZIP" | sha512sum -c -

# Only the dedicated server: game data, crypto key, Linux server binary, licences.
# Skips the Windows/macOS/client binaries and sources (~130 MB).
unzip -q "$ZIP" 'Xonotic/data/*' Xonotic/key_0.d0pk Xonotic/xonotic-linux64-dedicated \
    'Xonotic/server/*' Xonotic/COPYING 'Xonotic/GPL-*'

echo "------ Building image"
docker build --pull -t "$IMAGE:$VERSION" -t "$IMAGE:latest" .

echo "------ Testing image"
./test.sh "$IMAGE" "$VERSION"

if $PUSH; then
    echo "------ Pushing image"
    docker image push "$IMAGE:$VERSION"
    docker image push "$IMAGE:latest"
fi
