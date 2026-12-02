#!/usr/bin/env bash
# Renders the XScreenSaver "Atlantis" hack on a hidden X display and saves a
# seamless 90 second loop (the last 3 seconds crossfade into the first 3).
# Usage: scripts/record-atlantis.sh [output.mp4] [WIDTHxHEIGHT]
set -euo pipefail

OUT="${1:-$HOME/Videos/wallpapers/atlantis.mp4}"
SIZE="${2:-1920x1080}"
W="${SIZE%x*}"
H="${SIZE#*x}"
LOOP=90
FADE=3
DISP=:99
HACK=/usr/libexec/xscreensaver/atlantis

[ -x "$HACK" ] || { echo "Missing $HACK (install xscreensaver-gl-extra)" >&2; exit 1; }
mkdir -p "$(dirname "$OUT")"
TMP="$(mktemp -d)"
trap 'kill "${AP:-}" "${XP:-}" 2>/dev/null || true; rm -rf "$TMP"' EXIT

# On a Wayland session libEGL guesses the Wayland platform for this X11 client
# and crashes (seen with the NVIDIA driver), so force the X11 platform.
unset WAYLAND_DISPLAY
export EGL_PLATFORM=x11

# Render 2px larger on each side and crop, to hide the window border.
Xvfb "$DISP" -screen 0 "$((W + 4))x$((H + 4))x24" +extension GLX >/dev/null 2>&1 &
XP=$!
sleep 2
DISPLAY="$DISP" "$HACK" -window -geometry "$((W + 4))x$((H + 4))+0+0" >/dev/null 2>&1 &
AP=$!
sleep 5

echo "Recording $((LOOP + FADE)) seconds of Atlantis at ${W}x${H}..."
ffmpeg -y -loglevel error -f x11grab -draw_mouse 0 -framerate 30 \
    -video_size "${W}x${H}" -i "$DISP+2,2" -t $((LOOP + FADE)) \
    -c:v libx264 -preset veryfast -crf 16 -pix_fmt yuv420p "$TMP/raw.mp4"

echo "Building seamless loop..."
ffmpeg -y -loglevel error -i "$TMP/raw.mp4" -filter_complex "\
[0:v]split=3[a][b][c];\
[a]trim=0:$FADE,setpts=PTS-STARTPTS[head];\
[b]trim=$FADE:$LOOP,setpts=PTS-STARTPTS[body];\
[c]trim=$LOOP:$((LOOP + FADE)),setpts=PTS-STARTPTS[tail];\
[tail][head]xfade=transition=fade:duration=$FADE:offset=0[blend];\
[body][blend]concat=n=2:v=1[out]" -map "[out]" \
    -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart "$OUT"

echo "Saved $OUT"
