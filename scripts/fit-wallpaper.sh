#!/usr/bin/env bash
# Points Hanabi at an Atlantis video that covers the connected monitors,
# rendering one first (in the background, at low priority) when no video of
# that size exists yet. Videos are cached as atlantis-WIDTHxHEIGHT.mp4, so a
# monitor seen before switches instantly.
# Usage: scripts/fit-wallpaper.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
VIDEO_DIR="${ATLANTIS_VIDEO_DIR:-$HOME/Videos/wallpapers}"
SCHEMA=io.github.jeffshee.hanabi-extension
LOCK="${XDG_RUNTIME_DIR:-/tmp}/gnome-ocean-fit.lock"

# One fit at a time. A call that arrives during a render waits, then re-checks.
exec 9>"$LOCK"
flock 9

mkdir -p "$VIDEO_DIR"
while true; do
    size="$("$HERE/record-atlantis.sh" --print-size)"
    if [ -z "$size" ]; then
        echo "No monitors reported, nothing to do"
        exit 0
    fi

    video="$VIDEO_DIR/atlantis-$size.mp4"
    if [ -f "$video" ]; then
        if [ "$(gsettings get "$SCHEMA" video-path)" != "'$video'" ]; then
            gsettings set "$SCHEMA" video-path "$video"
            echo "Switched wallpaper to $video"
        fi
        exit 0
    fi

    echo "No video for $size yet, rendering $video"
    nice -n 19 "$HERE/record-atlantis.sh" "$video.part.mp4" "$size"
    mv "$video.part.mp4" "$video"
    # Loop: the monitors may have changed again while rendering.
done
