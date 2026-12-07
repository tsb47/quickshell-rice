"""Fixed terminal palettes and the wallpaper-derived auto palette.

The terminal files are written into the same managed location as rice-theme, so
a wallpaper change re-renders them in auto mode but keeps a fixed selection.
"""
import json
import os
from pathlib import Path

import rice_theme_formats

PALETTES = {
    "catppuccin-mocha": {
        "label": "Catppuccin Mocha", "mode": "dark",
        "bg": "#1e1e2e", "text": "#cdd6f4", "accent": "#89b4fa",
        "selected": "#585b70", "border": "#45475a", "panel": "#181825", "subtext": "#a6adc8",
        "ansi": ["#45475a", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#f5c2e7", "#94e2d5", "#bac2de",
                 "#585b70", "#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#f5c2e7", "#94e2d5", "#a6adc8"],
    },
    "gruvbox-dark": {
        "label": "Gruvbox Dark", "mode": "dark",
        "bg": "#282828", "text": "#ebdbb2", "accent": "#fabd2f",
        "selected": "#504945", "border": "#3c3836", "panel": "#1d2021", "subtext": "#bdae93",
        "ansi": ["#282828", "#cc241d", "#98971a", "#d79921", "#458588", "#b16286", "#689d6a", "#a89984",
                 "#928374", "#fb4934", "#b8bb26", "#fabd2f", "#83a598", "#d3869b", "#8ec07c", "#ebdbb2"],
    },
    "tokyo-night": {
        "label": "Tokyo Night", "mode": "dark",
        "bg": "#1a1b26", "text": "#c0caf5", "accent": "#7aa2f7",
        "selected": "#33467c", "border": "#414868", "panel": "#16161e", "subtext": "#a9b1d6",
        "ansi": ["#15161e", "#f7768e", "#9ece6a", "#e0af68", "#7aa2f7", "#bb9af7", "#7dcfff", "#a9b1d6",
                 "#414868", "#f7768e", "#9ece6a", "#e0af68", "#7aa2f7", "#bb9af7", "#7dcfff", "#c0caf5"],
    },
    "nord": {
        "label": "Nord", "mode": "dark",
        "bg": "#2e3440", "text": "#d8dee9", "accent": "#88c0d0",
        "selected": "#434c5e", "border": "#4c566a", "panel": "#272c36", "subtext": "#81a1c1",
        "ansi": ["#3b4252", "#bf616a", "#a3be8c", "#ebcb8b", "#81a1c1", "#b48ead", "#88c0d0", "#e5e9f0",
                 "#4c566a", "#bf616a", "#a3be8c", "#ebcb8b", "#81a1c1", "#b48ead", "#8fbcbb", "#eceff4"],
    },
    "rose-pine": {
        "label": "Rosé Pine", "mode": "dark",
        "bg": "#191724", "text": "#e0def4", "accent": "#c4a7e7",
        "selected": "#403d52", "border": "#26233a", "panel": "#1f1d2e", "subtext": "#908caa",
        "ansi": ["#26233a", "#eb6f92", "#31748f", "#f6c177", "#9ccfd8", "#c4a7e7", "#ebbcba", "#e0def4",
                 "#6e6a86", "#eb6f92", "#31748f", "#f6c177", "#9ccfd8", "#c4a7e7", "#ebbcba", "#e0def4"],
    },
    "solarized-light": {
        "label": "Solarized Light", "mode": "light",
        "bg": "#fdf6e3", "text": "#657b83", "accent": "#268bd2",
        "selected": "#eee8d5", "border": "#d5cbb4", "panel": "#eee8d5", "subtext": "#839496",
        "ansi": ["#073642", "#dc322f", "#859900", "#b58900", "#268bd2", "#d33682", "#2aa198", "#eee8d5",
                 "#002b36", "#cb4b16", "#586e75", "#657b83", "#839496", "#6c71c4", "#93a1a1", "#fdf6e3"],
    },
}


def config_path():
    root = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    return root / "rice/terminal-palette.json"


def theme_root():
    return Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "rice/theme"


def selected():
    try:
        value = json.loads(config_path().read_text())
    except (OSError, ValueError):
        return None
    if value.get("mode") != "fixed":
        return None
    palette = PALETTES.get(value.get("name"))
    if not palette:
        return None
    return {"name": value["name"], "roles": palette, "ansi": palette["ansi"]}


def files(palette):
    return rice_theme_formats.render_terminal(palette["roles"], palette["ansi"])


def write(palette):
    root = theme_root()
    root.mkdir(parents=True, exist_ok=True)
    for name, text in files(palette).items():
        path = root / name
        temporary = path.with_name(path.name + ".tmp")
        temporary.write_text(text)
        temporary.replace(path)
    return root


def set_fixed(name):
    if name not in PALETTES:
        raise ValueError("Unknown palette: " + name)
    path = config_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({"mode": "fixed", "name": name}, indent=2) + "\n")
    return write({"name": name, "roles": PALETTES[name], "ansi": PALETTES[name]["ansi"]})


def set_auto():
    config_path().unlink(missing_ok=True)
