#!/usr/bin/env bash
# release.sh - Build a release zip for Nexus Mods distribution
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VERSION="${1:-$(date +%Y%m%d)}"
OUT="$SCRIPT_DIR/dist/LofiNotify-$VERSION.zip"

echo "Building plugin..."
cd "$SCRIPT_DIR/LofiNotifyPlugin"
dotnet build -c Release --verbosity minimal

echo "Packaging release..."
mkdir -p "$SCRIPT_DIR/dist"
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT

mkdir "$STAGING/LofiNotify"
cp "$SCRIPT_DIR/LofiNotifyPlugin/bin/Release/net472/LofiNotifyPlugin.dll" "$STAGING/LofiNotify/"
cp "$SCRIPT_DIR/install.sh"              "$STAGING/LofiNotify/"
cp "$SCRIPT_DIR/lofinotify-watcher.sh"   "$STAGING/LofiNotify/"
cp "$SCRIPT_DIR/lofinotify.service"      "$STAGING/LofiNotify/"

cd "$STAGING"
zip -rq "$OUT" LofiNotify/

echo "Release: $OUT"
echo "Contents:"
unzip -l "$OUT"
