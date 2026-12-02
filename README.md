# gnome-ocean-lockscreen

The sharks, whale and dolphins from the XScreenSaver **Atlantis** hack (the one Lubuntu
shows on its lock screen), as a live wallpaper and lock screen on GNOME.

Tested on Ubuntu 26.04 with GNOME Shell 50 on Wayland and an NVIDIA GPU.

## What you get

- **Live desktop wallpaper**: a seamless 90 second Atlantis loop played by
  [Hanabi](https://github.com/jeffshee/gnome-ext-hanabi).
- **Live lock screen**: Hanabi keeps playing behind the lock screen, and
  `no-lock-blur` removes GNOME's heavy lock screen blur so the fish stay visible.
- **Follows your monitors**: a user service watches for monitor changes and switches to,
  or renders, a video that fits the new layout.
- **Screen stays on after locking**: `lock-stay-on` keeps the display on for 10 minutes
  after you lock while on AC power, then lets GNOME blank it as usual. On battery it does nothing.

## Install

```bash
git clone https://github.com/espinosacodes/gnome-ocean-lockscreen.git
cd gnome-ocean-lockscreen
./install.sh              # picks or renders a video that fits your monitors
./install.sh --rerecord   # always renders a fresh one
```

The bundled video is 1920x1080. If your monitors need another size (ultrawide,
4K, a mix), `install.sh` renders a matching one, which takes a few minutes.
After that the `gnome-ocean-monitors` service handles new monitors on its own.

Then log out and back in. On Wayland, GNOME Shell only picks up new extensions at login.

## Layout

| Path | What it is |
| --- | --- |
| `install.sh` | Installs packages, builds Hanabi at a pinned commit, installs and enables everything |
| `scripts/fit-wallpaper.sh` | Points Hanabi at the cached video for the current monitors, rendering it first if missing |
| `scripts/watch-monitors.sh` | Runs `fit-wallpaper.sh` at login and on every Mutter `MonitorsChanged` signal |
| `systemd/gnome-ocean-monitors.service` | User service that runs the watcher with the graphical session |
| `scripts/record-atlantis.sh` | Renders Atlantis on a hidden Xvfb display and builds the seamless loop; `--print-size` shows the size it would pick |
| `video/atlantis.mp4` | Pre-rendered 1920x1080, 30 fps, 90 second loop |
| `extensions/no-lock-blur@santiago.local` | Overrides `UnlockDialog._updateBackgroundEffects` to drop the blur |
| `extensions/lock-stay-on@santiago.local` | Holds a session idle inhibitor for a few minutes after locking on AC |

## Tweaks

- Lock screen dim: `BRIGHTNESS` in `extensions/no-lock-blur@santiago.local/extension.js`
  (`1.0` is no dim, GNOME's default is `0.65`).
- Stay-on time: `STAY_ON_MINUTES` in `extensions/lock-stay-on@santiago.local/extension.js`.
- Hanabi options: `gnome-extensions prefs hanabi-extension@jeffshee.github.io`.

After editing an installed extension, log out and back in.

## Resolutions and multiple monitors

Hanabi plays one video on every monitor, in "cover" mode (`content-fit 2`), so the video
has to be at least as wide, in aspect ratio, as the widest monitor. `record-atlantis.sh`
asks Mutter for the current mode of every monitor and renders at the largest width with
the widest aspect ratio. With a 3440x1440 ultrawide and a 1920x1080 laptop that is
3440x1440: the ultrawide shows the whole frame and the laptop loses some ocean at the sides.

### New monitors

`install.sh` copies the scripts to `~/.local/lib/gnome-ocean-lockscreen/` and enables the
`gnome-ocean-monitors` user service. Videos are cached in `~/Videos/wallpapers/` as
`atlantis-WIDTHxHEIGHT.mp4`. When the monitor layout changes:

- If a video for the new size is cached, Hanabi switches to it right away.
- If not, the current video keeps playing while the new one renders in the background at
  low priority (a few minutes), then Hanabi switches to it. The next time that layout
  shows up the switch is instant.

Check what it did with `journalctl --user -u gnome-ocean-monitors`.

### Rendering by hand

To render a specific size, pass it explicitly:

```bash
scripts/record-atlantis.sh ~/Videos/wallpapers/atlantis.mp4 3840x2160
```

Rendering is frame-exact rather than real-time. Software OpenGL in Xvfb only reaches about
15 fps at 4K, and Atlantis moves one step per drawn frame, so the script holds every frame
on screen for 100 ms, grabs the screen at 20 fps, drops repeated grabs with `mpdecimate`
and re-times the unique frames to 30 fps. It is slower than real time (about 8 minutes at
3440x1440) but never stutters at any size.

## Notes

- Both extensions declare `shell-version: ["50"]`. On a newer GNOME, check that
  `UnlockDialog._updateBackgroundEffects` still exists, then add the version to `metadata.json`.
- `record-atlantis.sh` sets `EGL_PLATFORM=x11` and unsets `WAYLAND_DISPLAY`. Without that,
  Atlantis segfaults on a Wayland session because libEGL picks the Wayland platform for an X11 client.
- Ubuntu's Atlantis is in `xscreensaver-gl-extra`, not `xscreensaver-gl`.

## Undo

```bash
systemctl --user disable --now gnome-ocean-monitors.service
gnome-extensions disable hanabi-extension@jeffshee.github.io
gnome-extensions disable no-lock-blur@santiago.local
gnome-extensions disable lock-stay-on@santiago.local
```

If the session misbehaves, switch to a TTY (Ctrl+Alt+F3) and run the commands there.

## Credits

- Atlantis by Mark J. Kilgard, ported to XScreenSaver by Jamie Zawinski. The video in
  `video/` is a recording of it.
- Hanabi by Jeff Shee (GPL-3.0), built from source by `install.sh` and not vendored here.
- The two extensions and scripts in this repo are MIT licensed.
