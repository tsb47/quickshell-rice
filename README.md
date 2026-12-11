# Rice desktop

Repository: https://github.com/tsb47/quickshell-rice

A native [Quickshell](https://quickshell.org/) desktop for Hyprland: bar,
popovers, edge drawers, launcher, stage/settings, desktop widgets, wallpaper
theming, lock-screen helpers and terminal palettes.

This repository contains the shell, the helper scripts, the Hyprland rice
configuration, user units and an installer.

## Install

```sh
git clone https://github.com/tsb47/quickshell-rice.git rice
cd rice
./install.sh --check-only   # report missing commands without changing anything
./install.sh                # back up, replace conflicts, install and start
```

Supported on Ubuntu/Debian and Arch. The installer:

- checks/installs the package dependencies available from the distro (and AUR
  helpers on Arch if present);
- links `fd` to `fdfind` where Debian names it differently;
- backs up the existing Quickshell, complete Hyprland, terminal, Vim, swaync,
  btop, fuzzel, systemd and rice configuration to
  `~/.local/state/desktop-backups/rice-install-<timestamp>/`;
- replaces the shell and Hyprland rice trees instead of layering over stale
  files, moves a legacy `hyprland.conf` aside, and installs the Lua entrypoint;
- stops and masks conflicting panels, notification daemons, wallpaper daemons
  and theme watchers (`waybar`, `polybar`, standalone `swaync`/`hyprsunset`,
  `hyprpaper`/`swww`, `dunst`/`mako`, `wallust-theme` and the Ryoku clipboard
  watcher), then enables the rice equivalents including the clipboard watcher;
- installs the shell, helpers, palette command, Vim theme loader, Hyprland rice
  files and user units;
- installs the bundled wallpaper library into `~/Pictures/wallpapers` without
  overwriting existing images, and uses one of them as the default when no
  wallpaper is configured;
- creates an initial `~/.config/rice/look.json` when absent, prepares a
  tasteful default wallpaper fallback, and seeds the generated Hyprland, idle,
  theme, terminal and Vim files;
- enables the core user services (disable with `--no-services`);
- in a running Hyprland session, reloads Hyprland and restarts the rice shell
  so the replacement takes effect immediately (skip with `--no-start`).

Quickshell, `awww` (wallpaper daemon) and `matugen` are not packaged by Ubuntu
in the same way as Arch; the installer reports them if missing. On Ubuntu
install Quickshell from its release/source, `awww` from its release, and
`matugen` from its release or cargo.

If the installer did not start the session (for example a TTY install), run:

```sh
hyprctl reload
~/.local/bin/rice-start --restart
```

The installer prints the terminal include snippets for kitty, ghostty, foot,
alacritty and wezterm.

## Background services

One user service (`rice-watch.service`) hosts the persistent background work:
wallpaper colour sync, the battery power policy, Bluetooth audio routing,
display-profile autoloading, crash notifications, the system sampler and the
notification feed. They share one Python process instead of one interpreter
per watcher.

```sh
rice-watch status
tail -f ~/.local/state/rice/rice-watch.log
```

Every service still has a standalone command for debugging and scripts:
`rice-theme watch`, `rice-power-policy`, `rice-audio-watch`,
`rice-display-autoload`, `rice-agent-crash-notify`, `rice-system watch` and
`rice-notification-feed`. The notification and system streams are Unix sockets
in `$XDG_RUNTIME_DIR/rice/`.

## Terminal palettes

```sh
rice-terminal-palette list
rice-terminal-palette choose
rice-terminal-palette preview tokyo-night
rice-terminal-palette set gruvbox-dark
rice-terminal-palette auto
```

`auto` is the default: terminal colours are derived from the wallpaper, using
the complementary highlight palette, and are regenerated automatically when the
wallpaper changes. A fixed selection (Catppuccin, Gruvbox, Tokyo Night, Nord,
Rosé Pine, Solarized) is preserved across wallpaper changes. The command writes
the same managed files as `rice-theme` and reloads running kitty, ghostty and
foot instances.

The wallpaper theme also installs two Vim colorschemes:

- `rice-complement` — the default, led by the wallpaper's split-complement
  accent;
- `rice-wallpaper` — the same rich group set led by the wallpaper accent.

Both are written to `~/.vim/colors` on every wallpaper change and refreshed in a
running Vim when it regains focus, so `:colorscheme rice-complement` and
`:colorscheme rice-wallpaper` always match the current wallpaper.

## Wallpapers

The repository bundles a starter library under `assets/wallpapers`:

- `Favourite Wallpapers/`
- `Dynamic-Wallpapers/Light/`
- `Dynamic-Wallpapers/Dark/`

The installer copies missing images into `~/Pictures/wallpapers` and keeps any
files already there. The author's `Ubuntu/` folder is deliberately not bundled;
it links into `/usr/share/backgrounds`, which the picker already scans as
`System backgrounds`. When no wallpaper is configured, the installer uses a
bundled favourite as the starting image; the small generated gradient remains a
fallback for installs without the bundled library.

## Development

```sh
make check        # schema drift, generated defaults, helpers, JS tests, format, lint
make smoke        # private nested Hyprland + isolated settings + UI checks
make fmt          # qmlformat -i
make fmt-check    # qmlformat comparison without modifying files
make lint         # type-aware qmllint using tools/qmltypes
make test-js      # launcher/calculator/wallpaper/schema JS tests
make install-helpers
make sync-helpers
```

`tools/qmltypes` is generated from Quickshell v0.3.1 / Qt 6.10.2 so qmllint can
resolve `Quickshell.*`. Regenerate it with the commands in
`tools/qmltypes/README.md` after a Quickshell or Qt update. `qmldir` is
generated by `tools/gen_qmldir.py` and checked by `make check`.

A pre-commit hook (`.githooks/pre-commit`, enabled with
`git config core.hooksPath .githooks`) runs `make check`.

## Layout

- `shell.qml` — ShellRoot, IPC, shared `VolumeFeedback`/`Stats`/status.
- `SettingsStore.qml` — singleton settings store (optimistic, live-apply).
- `DesktopStatus.qml` — shared Pipewire/Network/Bluetooth/UPower/Mpris state.
- `Schema.js` — generated defaults plus QML helpers.
- `SettingsIndex.js` — settings page registry.
- `Launcher*` — launcher state, providers and view.
- `DesktopWidgets.qml` / `DesktopWidget.qml` — one desktop layer per screen.
- `helpers/bin` — installed `rice-*` commands.
- `helpers/lib` — Python libraries, the `rice_services` background-service
  package, wallpapers, terminal palettes, lock theme, session-activity source
  and theme templates.
- `hypr/` — Hyprland rice Lua files and a `hyprland.lua` template.
- `units/` — user systemd units.
- `tests/`, `tools/` — checks, lint metadata and the headless harness.

## Requirements

Core: Quickshell, Hyprland, Qt 6.10 QML modules, PipeWire, WirePlumber,
NetworkManager, BlueZ, UPower, MPRIS, `awww`, SwayNC, `cliphist`,
`wl-clipboard`, `brightnessctl`, `fd`, `matugen`, `qalc`, Python 3 with Pillow
and NumPy, PyGObject for the calendar page.
