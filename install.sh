#!/usr/bin/env bash
# Sets up the Atlantis live wallpaper and lock screen on GNOME (Wayland).
# Usage: ./install.sh [--rerecord]
#   The bundled video is 1920x1080. When the connected monitors need another
#   size (ultrawide, 4K), a matching video is rendered, which takes a few
#   minutes. A user service then keeps doing that whenever the monitors change.
#   --rerecord drops the cached video for the current size and renders it again.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
VIDEO_DIR="$HOME/Videos/wallpapers"
LIB_DIR="$HOME/.local/lib/gnome-ocean-lockscreen"
SERVICE=gnome-ocean-monitors.service
HANABI_UUID="hanabi-extension@jeffshee.github.io"
# Pinned for reproducibility; the main branch targets GNOME 50+ on Wayland.
HANABI_COMMIT="5cf194f6601167af20d9ad69564d76d52f24d734"
OWN_EXTENSIONS=(no-lock-blur@santiago.local lock-stay-on@santiago.local)

enable_extension() {
    local uuid="$1" current
    current="$(gsettings get org.gnome.shell enabled-extensions)"
    if [[ "$current" != *"'$uuid'"* ]]; then
        if [[ "$current" == "@as []" || "$current" == "[]" ]]; then
            gsettings set org.gnome.shell enabled-extensions "['$uuid']"
        else
            gsettings set org.gnome.shell enabled-extensions "${current%]}, '$uuid']"
        fi
    fi
}

echo "==> Installing packages"
sudo apt-get install -y git meson ninja-build nodejs npm ffmpeg \
    libgtk-4-media-gstreamer xscreensaver-gl-extra xvfb

echo "==> Building Hanabi ($HANABI_COMMIT)"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
git -C "$BUILD" init -q
git -C "$BUILD" fetch -q --depth 1 https://github.com/jeffshee/gnome-ext-hanabi.git "$HANABI_COMMIT"
git -C "$BUILD" checkout -q FETCH_HEAD
(cd "$BUILD" && npm ci --ignore-scripts --no-audit --no-fund && make install)

echo "==> Installing own extensions"
mkdir -p "$EXT_DIR"
for uuid in "${OWN_EXTENSIONS[@]}"; do
    rm -rf "${EXT_DIR:?}/$uuid"
    cp -r "$REPO/extensions/$uuid" "$EXT_DIR/"
done

echo "==> Installing the monitor watcher"
mkdir -p "$LIB_DIR" "$HOME/.config/systemd/user" "$VIDEO_DIR"
cp "$REPO"/scripts/*.sh "$LIB_DIR/"
cp "$REPO/systemd/$SERVICE" "$HOME/.config/systemd/user/"
[ -f "$VIDEO_DIR/atlantis-1920x1080.mp4" ] || cp "$REPO/video/atlantis.mp4" "$VIDEO_DIR/atlantis-1920x1080.mp4"
if [[ "${1:-}" == "--rerecord" ]]; then
    rm -f "$VIDEO_DIR/atlantis-$("$LIB_DIR/record-atlantis.sh" --print-size).mp4"
fi

echo "==> Configuring Hanabi"
# Renders a video for the current monitors first if needed (a few minutes).
"$LIB_DIR/fit-wallpaper.sh"
gsettings set io.github.jeffshee.hanabi-extension mute true
gsettings set io.github.jeffshee.hanabi-extension show-on-lock-screen true
# 2 is Gtk.ContentFit.COVER: fill every monitor, trimming the overflow instead of letterboxing.
gsettings set io.github.jeffshee.hanabi-extension content-fit 2

echo "==> Enabling extensions"
gsettings set org.gnome.shell disable-user-extensions false
for uuid in "$HANABI_UUID" "${OWN_EXTENSIONS[@]}"; do
    enable_extension "$uuid"
done

systemctl --user daemon-reload
systemctl --user enable --now "$SERVICE"

echo
echo "Done. Log out and back in so GNOME Shell loads the extensions."
