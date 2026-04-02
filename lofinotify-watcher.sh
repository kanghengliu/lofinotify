#!/usr/bin/env bash
# lofinotify-watcher.sh - Watches for pomodoro timer events from the game
# and sends desktop notifications via notify-send.
#
# Usage: ./lofinotify-watcher.sh [event_dir]
# Default event_dir: /tmp/lofinotify

set -euo pipefail

EVENT_DIR="${1:-/tmp/lofinotify}"
EVENT_FILE="$EVENT_DIR/events"
APP_NAME="Chill With You"

# Notification urgency per event type
declare -A URGENCY=(
    [POMODORO_START]="low"
    [WORK_END]="critical"
    [BREAK_END]="critical"
    [POMODORO_COMPLETE]="critical"
    [PAUSE]="low"
    [UNPAUSE]="low"
    [TIMER_RESET]="normal"
)

# Notification icons (freedesktop icon names)
declare -A ICONS=(
    [POMODORO_START]="media-playback-start"
    [WORK_END]="media-playback-pause"
    [BREAK_END]="media-playback-start"
    [POMODORO_COMPLETE]="emblem-ok-symbolic"
    [PAUSE]="media-playback-pause"
    [UNPAUSE]="media-playback-start"
    [TIMER_RESET]="media-playback-stop"
)

# Notification title per event type
declare -A TITLES=(
    [POMODORO_START]="Pomodoro Started"
    [WORK_END]="Time for a Break!"
    [BREAK_END]="Back to Work!"
    [POMODORO_COMPLETE]="Pomodoro Complete!"
    [PAUSE]="Timer Paused"
    [UNPAUSE]="Timer Resumed"
    [TIMER_RESET]="Timer Stopped"
)

# Only send notifications for these event types (skip noisy ones)
NOTIFY_EVENTS="POMODORO_START WORK_END BREAK_END POMODORO_COMPLETE TIMER_RESET"

mkdir -p "$EVENT_DIR"

# Clear stale events from previous sessions
: > "$EVENT_FILE"

echo "[lofinotify] Watching $EVENT_FILE for pomodoro events..."
echo "[lofinotify] Notifications will be sent via notify-send"

# Use tail -F (capital F) to follow even if file is recreated
tail -n 0 -F "$EVENT_FILE" 2>/dev/null | while IFS='|' read -r timestamp event_type detail; do
    # Skip empty lines
    [[ -z "$event_type" ]] && continue

    # Strip whitespace
    event_type="${event_type// /}"

    echo "[lofinotify] $(date '+%H:%M:%S') Event: $event_type - $detail"

    # Only notify for important events
    if [[ " $NOTIFY_EVENTS " != *" $event_type "* ]]; then
        continue
    fi

    title="${TITLES[$event_type]:-$event_type}"
    icon="${ICONS[$event_type]:-dialog-information}"
    urgency="${URGENCY[$event_type]:-normal}"

    notify-send \
        --app-name="$APP_NAME" \
        --urgency="$urgency" \
        --icon="$icon" \
        --expire-time=10000 \
        "$title" \
        "$detail" 2>/dev/null || true
done
