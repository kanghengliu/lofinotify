#!/usr/bin/env bash
# install.sh - Install LofiNotify mod for "Chill With You Lo-Fi Story"
#
# Everything is installed into the game directory. After running this
# script, the downloaded mod folder can be deleted.
#
# Installed files:
#   $GAME_DIR/BepInEx/                     (mod framework, downloaded if missing)
#   $GAME_DIR/BepInEx/plugins/LofiNotifyPlugin.dll
#   $GAME_DIR/lofinotify/lofinotify-watcher.sh
#   $GAME_DIR/lofinotify/uninstall.sh
#   ~/.config/systemd/user/lofinotify.service

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# Support both release layout (DLL next to script) and dev layout
if [[ -f "$SCRIPT_DIR/LofiNotifyPlugin.dll" ]]; then
    PLUGIN_DLL="$SCRIPT_DIR/LofiNotifyPlugin.dll"
else
    PLUGIN_DLL="$SCRIPT_DIR/LofiNotifyPlugin/bin/Release/net472/LofiNotifyPlugin.dll"
fi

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

MOD_DIR="$GAME_DIR/lofinotify"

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
    echo "[1/5] BepInEx not found — downloading v${BEPINEX_VERSION}..."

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
    echo "[1/5] BepInEx already present, skipping download."
fi

# 2. Install plugin DLL
echo "[2/5] Installing BepInEx plugin..."
mkdir -p "$GAME_DIR/BepInEx/plugins"
cp "$PLUGIN_DLL" "$GAME_DIR/BepInEx/plugins/"
echo "  -> Copied LofiNotifyPlugin.dll"

# 3. Copy watcher script into game directory
echo "[3/5] Installing watcher script..."
mkdir -p "$MOD_DIR"
cp "$SCRIPT_DIR/lofinotify-watcher.sh" "$MOD_DIR/"
chmod +x "$MOD_DIR/lofinotify-watcher.sh"
echo "  -> Copied lofinotify-watcher.sh"

# 4. Install systemd service (points to the copy in game dir)
echo "[4/5] Installing systemd user service..."
mkdir -p "$HOME/.config/systemd/user"
# Write service file directly — systemd needs \s (space) escaped in ExecStart
WATCHER="$MOD_DIR/lofinotify-watcher.sh"
cat > "$HOME/.config/systemd/user/lofinotify.service" <<SVCEOF
[Unit]
Description=LofiNotify - Pomodoro timer notifications for Chill With You

[Service]
Type=simple
ExecStart=${WATCHER// /\\x20}
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
SVCEOF
systemctl --user daemon-reload
systemctl --user enable lofinotify.service
systemctl --user start lofinotify.service
echo "  -> Service installed and started"

# 5. Generate uninstall script in game directory
echo "[5/5] Generating uninstall script..."
cat > "$MOD_DIR/uninstall.sh" <<'UNINSTALL'
#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GAME_DIR="$(dirname "$SCRIPT_DIR")"

echo "=== LofiNotify Uninstaller ==="
echo "Game directory: $GAME_DIR"
echo ""

# Stop and remove systemd service
if systemctl --user is-active lofinotify.service &>/dev/null; then
    systemctl --user stop lofinotify.service
fi
if systemctl --user is-enabled lofinotify.service &>/dev/null; then
    systemctl --user disable lofinotify.service
fi
rm -f "$HOME/.config/systemd/user/lofinotify.service"
systemctl --user daemon-reload
echo "  -> Removed systemd service"

# Remove plugin
rm -f "$GAME_DIR/BepInEx/plugins/LofiNotifyPlugin.dll"
echo "  -> Removed LofiNotifyPlugin.dll"

# Remove mod directory (this script is inside it, so delete last)
rm -f "$GAME_DIR/lofinotify/lofinotify-watcher.sh"
# Self-delete
rm -f "$GAME_DIR/lofinotify/uninstall.sh"
rmdir "$GAME_DIR/lofinotify" 2>/dev/null || true
echo "  -> Removed lofinotify/"

# Clean up events
rm -rf /tmp/lofinotify
echo "  -> Cleaned up /tmp/lofinotify"

echo ""
echo "=== Uninstall complete! ==="
echo "Note: BepInEx was left in place (other mods may use it)."
echo "To remove BepInEx too, delete these from the game folder:"
echo "  BepInEx/  doorstop_config.ini  winhttp.dll  .doorstop_version  changelog.txt"
UNINSTALL
chmod +x "$MOD_DIR/uninstall.sh"
echo "  -> Created uninstall.sh"

echo ""
echo "=== Installation complete! ==="
echo ""
echo "  IMPORTANT: Set the winhttp DLL override for Proton."
echo "  Add this to the game's Steam launch options:"
echo ""
echo "    WINEDLLOVERRIDES=\"winhttp=n,b\" %command%"
echo ""
echo "  Or use protontricks to add the winhttp override:"
echo "    protontricks <appid> winecfg"
echo "    -> Libraries tab -> Add 'winhttp' override"
echo ""
echo "Installed to: $MOD_DIR"
echo "To uninstall:  $MOD_DIR/uninstall.sh"
echo ""
echo "Watcher status:  systemctl --user status lofinotify"
echo "Watcher logs:    journalctl --user -u lofinotify -f"
echo ""
echo "You can now delete this download folder."
