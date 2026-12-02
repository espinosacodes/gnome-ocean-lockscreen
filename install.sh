#!/usr/bin/env bash
# Sets up the Atlantis live wallpaper and lock screen on GNOME (Wayland).
# Usage: ./install.sh [--rerecord]
#   The bundled video is 1920x1080. When the connected monitors need another
#   size (ultrawide, 4K), a matching video is rendered instead, which takes a
#   few minutes. --rerecord forces a fresh render even at 1920x1080.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
VIDEO="$HOME/Videos/wallpapers/atlantis.mp4"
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

echo "==> Placing the video"
mkdir -p "$(dirname "$VIDEO")"
NEEDED="$("$REPO/scripts/record-atlantis.sh" --print-size)"
NEEDED="${NEEDED:-1920x1080}"
if [[ "${1:-}" == "--rerecord" || "$NEEDED" != "1920x1080" ]]; then
    "$REPO/scripts/record-atlantis.sh" "$VIDEO" "$NEEDED"
else
    cp "$REPO/video/atlantis.mp4" "$VIDEO"
fi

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

echo "==> Configuring Hanabi"
gsettings set io.github.jeffshee.hanabi-extension video-path "$VIDEO"
gsettings set io.github.jeffshee.hanabi-extension mute true
gsettings set io.github.jeffshee.hanabi-extension show-on-lock-screen true
# 2 is Gtk.ContentFit.COVER: fill every monitor, trimming the overflow instead of letterboxing.
gsettings set io.github.jeffshee.hanabi-extension content-fit 2

echo "==> Enabling extensions"
gsettings set org.gnome.shell disable-user-extensions false
for uuid in "$HANABI_UUID" "${OWN_EXTENSIONS[@]}"; do
    enable_extension "$uuid"
done

echo
echo "Done. Log out and back in so GNOME Shell loads the extensions."
