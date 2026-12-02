# gnome-ocean-lockscreen

The sharks, whale and dolphins from the XScreenSaver **Atlantis** hack (the one Lubuntu
shows on its lock screen), as a live wallpaper and lock screen on GNOME.

Tested on Ubuntu 26.04 with GNOME Shell 50 on Wayland and an NVIDIA GPU.

## What you get

- **Live desktop wallpaper**: a seamless 90 second Atlantis loop played by
  [Hanabi](https://github.com/jeffshee/gnome-ext-hanabi).
- **Live lock screen**: Hanabi keeps playing behind the lock screen, and
  `no-lock-blur` removes GNOME's heavy lock screen blur so the fish stay visible.
- **Screen stays on after locking**: `lock-stay-on` keeps the display on for 10 minutes
  after you lock while on AC power, then lets GNOME blank it as usual. On battery it does nothing.

## Install

```bash
git clone https://github.com/espinosacodes/gnome-ocean-lockscreen.git
cd gnome-ocean-lockscreen
./install.sh              # uses the bundled 1080p video
./install.sh --rerecord   # or renders a fresh video at this screen's resolution
```

Then log out and back in. On Wayland, GNOME Shell only picks up new extensions at login.

## Layout

| Path | What it is |
| --- | --- |
| `install.sh` | Installs packages, builds Hanabi at a pinned commit, installs and enables everything |
| `scripts/record-atlantis.sh` | Renders Atlantis on a hidden Xvfb display and builds the seamless loop |
| `video/atlantis.mp4` | Pre-rendered 1920x1080, 30 fps, 90 second loop |
| `extensions/no-lock-blur@santiago.local` | Overrides `UnlockDialog._updateBackgroundEffects` to drop the blur |
| `extensions/lock-stay-on@santiago.local` | Holds a session idle inhibitor for a few minutes after locking on AC |

## Tweaks

- Lock screen dim: `BRIGHTNESS` in `extensions/no-lock-blur@santiago.local/extension.js`
  (`1.0` is no dim, GNOME's default is `0.65`).
- Stay-on time: `STAY_ON_MINUTES` in `extensions/lock-stay-on@santiago.local/extension.js`.
- Hanabi options: `gnome-extensions prefs hanabi-extension@jeffshee.github.io`.

After editing an installed extension, log out and back in.

## Notes

- Both extensions declare `shell-version: ["50"]`. On a newer GNOME, check that
  `UnlockDialog._updateBackgroundEffects` still exists, then add the version to `metadata.json`.
- `record-atlantis.sh` sets `EGL_PLATFORM=x11` and unsets `WAYLAND_DISPLAY`. Without that,
  Atlantis segfaults on a Wayland session because libEGL picks the Wayland platform for an X11 client.
- Ubuntu's Atlantis is in `xscreensaver-gl-extra`, not `xscreensaver-gl`.

## Undo

```bash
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
