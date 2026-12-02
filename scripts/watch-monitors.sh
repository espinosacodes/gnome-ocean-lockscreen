#!/usr/bin/env bash
# Re-fits the wallpaper on login and every time the monitor layout changes
# (plugging in a monitor, changing a resolution). Run by the
# gnome-ocean-monitors systemd user service.
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"

"$HERE/fit-wallpaper.sh" &

gdbus monitor --session --dest org.gnome.Mutter.DisplayConfig \
    --object-path /org/gnome/Mutter/DisplayConfig |
    while read -r line; do
        [[ "$line" == *MonitorsChanged* ]] || continue
        # A hotplug emits several signals in a row; wait until it settles.
        while read -r -t 3 _; do :; done
        "$HERE/fit-wallpaper.sh" &
    done
