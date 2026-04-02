#!/usr/bin/env bash
# install.sh - Install LofiNotify mod for "Chill With You Lo-Fi Story"
#
# This script:
# 1. Copies the BepInEx plugin DLL to the game's plugin directory
# 2. Installs the systemd user service for desktop notifications
# 3. Configures Steam launch options for BepInEx + Proton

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

if [[ ! -d "$GAME_DIR/BepInEx" ]]; then
    echo "ERROR: BepInEx not found in game directory."
    echo "Download BepInEx 5.x (win_x64) and extract it to:"
    echo "  $GAME_DIR"
    exit 1
fi

# 1. Install plugin
echo "[1/3] Installing BepInEx plugin..."
mkdir -p "$GAME_DIR/BepInEx/plugins"
cp "$PLUGIN_DLL" "$GAME_DIR/BepInEx/plugins/"
echo "  -> Copied LofiNotifyPlugin.dll to BepInEx/plugins/"

# 2. Install systemd service
echo "[2/3] Installing systemd user service..."
mkdir -p "$HOME/.config/systemd/user"
sed "s|WATCHER_PATH_PLACEHOLDER|$SCRIPT_DIR/lofinotify-watcher.sh|" \
    "$SCRIPT_DIR/lofinotify.service" > "$HOME/.config/systemd/user/lofinotify.service"
systemctl --user daemon-reload
systemctl --user enable lofinotify.service
systemctl --user start lofinotify.service
echo "  -> Service installed and started"

# 3. Remind about winhttp override
echo "[3/3] Steam/Proton setup..."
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
