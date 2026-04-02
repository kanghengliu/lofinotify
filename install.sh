#!/usr/bin/env bash
# install.sh - Install LofiNotify mod for "Chill With You Lo-Fi Story"
#
# This script:
# 1. Downloads and extracts BepInEx if not already present
# 2. Copies the BepInEx plugin DLL to the game's plugin directory
# 3. Installs the systemd user service for desktop notifications
# 4. Configures Steam launch options for BepInEx + Proton

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PLUGIN_DLL="$SCRIPT_DIR/LofiNotifyPlugin/bin/Release/net472/LofiNotifyPlugin.dll"

# Resolve game directory
if [[ -n "${GAME_DIR:-}" ]]; then
    : # use caller-provided GAME_DIR
elif [[ -f "$SCRIPT_DIR/.gamedir" ]]; then
    GAME_DIR="$(cat "$SCRIPT_DIR/.gamedir")"
else
    # Try common Steam library paths
    for base in \
        "$HOME/.local/share/Steam/steamapps/common" \
        "$HOME/.steam/steam/steamapps/common" \
        "/mnt/"*/SteamLibrary/steamapps/common \
        "/run/media/$USER/"*/SteamLibrary/steamapps/common; do
        candidate="$base/Chill with You Lo-Fi Story"
        if [[ -d "$candidate" ]]; then
            GAME_DIR="$candidate"
            break
        fi
    done
fi

if [[ -z "${GAME_DIR:-}" ]]; then
    echo "ERROR: Could not find game directory."
    echo "Set it manually:  GAME_DIR=/path/to/game ./install.sh"
    echo "Or save it:       echo '/path/to/game' > .gamedir"
    exit 1
fi

echo "=== LofiNotify Installer ==="
echo "Game directory: $GAME_DIR"
echo ""

# Check prerequisites
if [[ ! -f "$PLUGIN_DLL" ]]; then
    echo "ERROR: Plugin DLL not found. Build it first:"
    echo "  cd LofiNotifyPlugin && dotnet build -c Release"
    exit 1
fi

# 1. Install BepInEx if missing
BEPINEX_VERSION="5.4.23.2"
BEPINEX_URL="https://github.com/BepInEx/BepInEx/releases/download/v${BEPINEX_VERSION}/BepInEx_win_x64_${BEPINEX_VERSION}.zip"

if [[ ! -d "$GAME_DIR/BepInEx/core" ]]; then
    echo "[1/4] BepInEx not found — downloading v${BEPINEX_VERSION}..."

    if ! command -v curl &>/dev/null && ! command -v wget &>/dev/null; then
        echo "ERROR: curl or wget required to download BepInEx."
        exit 1
    fi

    tmpzip="$(mktemp --suffix=.zip)"
    trap 'rm -f "$tmpzip"' EXIT

    if command -v curl &>/dev/null; then
        curl -fSL "$BEPINEX_URL" -o "$tmpzip"
    else
        wget -q "$BEPINEX_URL" -O "$tmpzip"
    fi

    echo "  Extracting to $GAME_DIR ..."
    unzip -qo "$tmpzip" -d "$GAME_DIR"
    rm -f "$tmpzip"
    trap - EXIT
    echo "  -> BepInEx v${BEPINEX_VERSION} installed"
else
    echo "[1/4] BepInEx already present, skipping download."
fi

# 2. Install plugin
echo "[2/4] Installing BepInEx plugin..."
mkdir -p "$GAME_DIR/BepInEx/plugins"
cp "$PLUGIN_DLL" "$GAME_DIR/BepInEx/plugins/"
echo "  -> Copied LofiNotifyPlugin.dll to BepInEx/plugins/"

# 3. Install systemd service
echo "[3/4] Installing systemd user service..."
mkdir -p "$HOME/.config/systemd/user"
sed "s|WATCHER_PATH_PLACEHOLDER|$SCRIPT_DIR/lofinotify-watcher.sh|" \
    "$SCRIPT_DIR/lofinotify.service" > "$HOME/.config/systemd/user/lofinotify.service"
systemctl --user daemon-reload
systemctl --user enable lofinotify.service
systemctl --user start lofinotify.service
echo "  -> Service installed and started"

# 4. Remind about winhttp override
echo "[4/4] Steam/Proton setup..."
echo ""
echo "  IMPORTANT: You need to set the winhttp DLL override for Proton."
echo "  Add this to the game's Steam launch options:"
echo ""
echo "    WINEDLLOVERRIDES=\"winhttp=n,b\" %command%"
echo ""
echo "  Or use protontricks to add the winhttp override:"
echo "    protontricks <appid> winecfg"
echo "    -> Libraries tab -> Add 'winhttp' override"
echo ""

echo "=== Installation complete! ==="
echo ""
echo "To check watcher status:  systemctl --user status lofinotify"
echo "To view watcher logs:     journalctl --user -u lofinotify -f"
echo "To test notifications:    notify-send 'Test' 'LofiNotify is working!'"
