#!/usr/bin/env bash
# Renders the XScreenSaver "Atlantis" hack on a hidden X display and saves a
# seamless 90 second loop (the last 3 seconds crossfade into the first 3).
#
# Usage: scripts/record-atlantis.sh [output.mp4] [WIDTHxHEIGHT]
#        scripts/record-atlantis.sh --print-size
#   Without a size, it picks one that covers every connected monitor: the
#   widest monitor width at the widest aspect ratio. Hanabi plays a single
#   video on all monitors in "cover" mode, so narrower screens only lose
#   some ocean at the sides.
#
# Software rendering cannot keep up in real time at ultrawide or 4K sizes, so
# the capture is frame-exact instead: Atlantis advances one step per drawn
# frame, so it is slowed down to hold every frame on screen for over 100 ms,
# the screen is grabbed faster than that, repeated grabs are dropped, and the
# unique frames are re-timed to 30 fps. It takes a few minutes but never
# stutters, whatever the resolution.
set -euo pipefail

OUT="${1:-$HOME/Videos/wallpapers/atlantis.mp4}"
SIZE="${2:-}"
FPS=30
LOOP=90
FADE=3
DISP=:99
HACK=/usr/libexec/xscreensaver/atlantis
HOLD_US=100000 # extra time each frame stays on screen
GRAB_FPS=20    # grabs per second, at least twice per held frame

detect_size() {
    # Current mode of every monitor, as reported by Mutter.
    gdbus call --session --dest org.gnome.Mutter.DisplayConfig \
        --object-path /org/gnome/Mutter/DisplayConfig \
        --method org.gnome.Mutter.DisplayConfig.GetCurrentState 2>/dev/null |
        grep -oE "'[0-9]+x[0-9]+@[0-9.]+'[^)]*'is-current': <true>" |
        grep -oE "^'[0-9]+x[0-9]+" | tr -d "'" |
        awk -Fx '{ if ($1 > w) w = $1; if ($1 / $2 > a) a = $1 / $2 }
                 END { if (w) { h = int(w / a / 2 + 0.5) * 2; print w "x" h } }'
}

if [ "${1:-}" = "--print-size" ]; then
    detect_size || true
    exit 0
fi

if [ -z "$SIZE" ]; then
    SIZE="$(detect_size || true)"
    SIZE="${SIZE:-1920x1080}"
fi
[ -x "$HACK" ] || { echo "Missing $HACK (install xscreensaver-gl-extra)" >&2; exit 1; }
W="${SIZE%x*}"
H="${SIZE#*x}"
FRAMES=$(((LOOP + FADE) * FPS))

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
DISPLAY="$DISP" "$HACK" -window -geometry "$((W + 4))x$((H + 4))+0+0" -delay "$HOLD_US" >/dev/null 2>&1 &
AP=$!
sleep 3

echo "Capturing $FRAMES frames of Atlantis at ${W}x${H} (a few minutes)..."
# mpdecimate drops grabs identical to the previous one, so each rendered frame is kept once.
ffmpeg -y -loglevel error -stats -f x11grab -draw_mouse 0 -framerate "$GRAB_FPS" \
    -video_size "${W}x${H}" -i "$DISP+2,2" \
    -vf "mpdecimate=hi=32:lo=8:frac=0:max=0,setpts=N/($FPS*TB)" -r "$FPS" \
    -frames:v "$FRAMES" -c:v libx264 -preset ultrafast -crf 8 -pix_fmt yuv420p "$TMP/raw.mp4"
kill "$AP" "$XP" 2>/dev/null || true

echo "Building seamless loop..."
ffmpeg -y -loglevel error -i "$TMP/raw.mp4" -filter_complex "\
[0:v]split=3[a][b][c];\
[a]trim=0:$FADE,setpts=PTS-STARTPTS[head];\
[b]trim=$FADE:$LOOP,setpts=PTS-STARTPTS[body];\
[c]trim=$LOOP:$((LOOP + FADE)),setpts=PTS-STARTPTS[tail];\
[tail][head]xfade=transition=fade:duration=$FADE:offset=0[blend];\
[body][blend]concat=n=2:v=1[out]" -map "[out]" \
    -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -movflags +faststart "$OUT"

echo "Saved $OUT (${W}x${H})"
