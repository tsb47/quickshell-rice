# Rice shell

Native Quickshell shell for this desktop. The live configuration is
`~/.config/quickshell/rice`; this directory is also a git repository.

## Layout

- `shell.qml` — ShellRoot, IPC, shared `VolumeFeedback`/`Stats`/status.
- `SettingsStore.qml` — singleton settings store (optimistic, live-apply).
- `DesktopStatus.qml` — shared Pipewire/Network/Bluetooth/UPower/Mpris state.
- `Schema.js` — generated defaults plus QML helpers.
- `SettingsIndex.js` — settings page registry.
- `Launcher*` — launcher state, providers (`LauncherProviders.qml`) and view.
- `DesktopWidgets.qml` / `DesktopWidget.qml` — one desktop layer per screen.
- `EdgeDrawer.qml`, `Bar*.qml`, `popups/`, `drawers/` — chrome.
- `helpers/` — versioned mirror of the installed `rice-*` helpers.
- `tests/`, `tools/`, `Makefile` — checks and the nested-compositor harness.

## Checks

```sh
make check          # schema drift, generated defaults, helper compile
make smoke          # private nested Hyprland, isolated settings, UI/provider checks
make fmt            # qmlformat -i (Qt 6.10)
make fmt-check      # fail if a tracked QML file is not qmlformat-clean
make lint           # type-aware qmllint using tools/qmltypes
make test-js        # pure JS unit tests (score, prefix, calc, web, wallpaper, schema)
make install-helpers
make sync-helpers
```

`make smoke` boots this shell in a private nested compositor with an isolated
copy of `look.json` and fixture wallpapers, exercises the design/system routes,
launcher providers, drawers, per-monitor desktop surfaces, the solid-bar
edge-to-edge screenshot, wallpaper catalogue loading, and fails on QML errors or
binding loops. The harness needs the live graphical
session and `grim`, `Hyprland`, and the Ryoku native runtime.

A pre-commit hook (`.githooks/pre-commit`, enabled with
`git config core.hooksPath .githooks`) runs `make check`, including the
type-aware qmllint pass.

## Runtime helper locations

`make install-helpers` copies `helpers/bin/*` to `~/.local/bin/` and
`helpers/lib/*.py` to `~/.local/share/rice/`. Edit helpers in the mirror and
install; `make sync-helpers` copies live edits back into the mirror.

The authoritative settings defaults and validation live in
`~/.local/share/rice/rice_settings.py` (mirrored at `helpers/lib/rice_settings.py`).
After changing them, run `make schema` and commit `Schema.js` with the change.
