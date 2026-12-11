#!/usr/bin/python3
"""Logic checks for the wallpaper catalogue and night-light schedule helpers."""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from datetime import date, datetime
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[1]
LIB = Path(os.environ.get("RICE_SETTINGS_LIB", Path.home() / ".local/share/rice"))
os.environ["RICE_MODULE_FILE"] = str(ROOT / "bar-modules.json")
sys.path.insert(0, str(LIB))

import rice_theme_formats  # noqa: E402
import rice_wallpapers  # noqa: E402
from PIL import Image  # noqa: E402


def load_nightlight():
    path = Path.home() / ".local/bin/rice-nightlight"
    loader = importlib.machinery.SourceFileLoader("rice_nightlight_test", str(path))
    spec = importlib.util.spec_from_loader("rice_nightlight_test", loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


def check_nightlight():
    nl = load_nightlight()
    tz = ZoneInfo("Pacific/Auckland")
    sunrise, sunset, polar = nl.solar_times(date(2026, 12, 8), -41.28678, 174.776044, tz)
    assert polar is None
    assert (sunrise.hour, sunrise.minute) == (5, 41), sunrise
    assert (sunset.hour, sunset.minute) == (20, 43), sunset

    original = nl.location
    try:
        nl.location = lambda: (-41.28678, 174.776044)
        assert nl.auto_is_night(datetime(2026, 12, 8, 12, 0, tzinfo=tz)) is False
        assert nl.auto_is_night(datetime(2026, 12, 8, 23, 0, tzinfo=tz)) is True
        # Polar night and midnight sun.
        nl.location = lambda: (78.22, 15.65)
        oslo = ZoneInfo("Europe/Oslo")
        assert nl.auto_is_night(datetime(2026, 12, 21, 12, 0, tzinfo=oslo)) is True
        assert nl.auto_is_night(datetime(2026, 6, 21, 12, 0, tzinfo=oslo)) is False
    finally:
        nl.location = original

    assert nl.current_mode({"nightlight_mode": "auto"}) == "auto"
    assert nl.current_mode({"nightlight_enabled": True}) == "on"
    assert nl.current_mode({}) == "off"


def check_vim_theme():
    palette = {
        "key": "abc123",
        "mode": "dark",
        "roles": {
            "bg": "#101010", "panel": "#181818", "surface": "#202020",
            "surfaceHi": "#282828", "border": "#404040", "text": "#e0e0e0",
            "subtext": "#c0c0c0", "faint": "#a0a0a0", "accent": "#88ccff",
            "secondary": "#aabbcc", "tertiary": "#ccbbee", "green": "#99ddbb",
            "yellow": "#eedd99", "red": "#ffaaaa", "highlight": "#ddbb88",
            "selected": "#334455", "hover": "#303030",
        },
        "ansi": ["#202020", "#ffaaaa", "#99ddbb", "#eedd99",
                 "#88ccff", "#ccbbee", "#aabbcc", "#e0e0e0",
                 "#a0a0a0", "#ffcccc", "#aaddcc", "#eeeebb",
                 "#aaddff", "#ddccee", "#ccddee", "#e0e0e0"],
    }
    text = rice_theme_formats.render_vim_colorscheme(palette, True, "rice-complement")
    # The first line is the shim's reload stamp; it must change with the palette.
    assert text.splitlines()[0].endswith("(rice-complement; abc123).")
    assert "let g:colors_name = 'rice-complement'" in text
    assert "set background=dark" in text
    assert "highlight clear" in text
    assert "call s:hi('Normal', '#e0e0e0', '#101010', 'NONE')" in text
    assert "call s:hi('Comment', '#a0a0a0', '', 'italic')" in text
    # The complementary variant leads with the split-complement colour.
    assert "call s:hi('StatusLine', '#101010', '#ddbb88', 'bold')" in text
    assert "call s:hi('Function', '#ddbb88', '', 'bold')" in text
    assert "call s:hi('terminal_color_15', '#e0e0e0', '', 'NONE')" in text
    assert "None" not in text

    base = rice_theme_formats.render_vim_colorscheme(palette, False, "rice-wallpaper")
    assert "call s:hi('StatusLine', '#101010', '#88ccff', 'bold')" in base
    assert "let g:colors_name = 'rice-wallpaper'" in base

    light = dict(palette, mode="light")
    assert "set background=light" in rice_theme_formats.render_vim_colorscheme(light, True, "rice-complement")


def check_cycle_serialises():
    helper = Path.home() / ".local/bin/rice-nightlight"
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        config = root / "rice"
        config.mkdir()
        look = config / "look.json"
        look.write_text(json.dumps({
            "nightlight_mode": "off",
            "nightlight_enabled": False,
            "nightlight_temperature": 3500,
        }))
        env = dict(os.environ, XDG_CONFIG_HOME=folder, XDG_RUNTIME_DIR=folder)
        # Each apply fails without a Hyprland socket, but the mode write still
        # happens under the lock. Three clicks must advance exactly three steps.
        processes = [subprocess.Popen([str(helper), "cycle"], env=env,
                                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                     for _ in range(3)]
        for process in processes:
            process.wait()
        assert json.loads(look.read_text())["nightlight_mode"] == "off"


def check_wallpapers():
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        user = root / "user"
        system = root / "system/Other/contents/images"
        user.mkdir()
        system.mkdir(parents=True)
        Image.new("RGB", (32, 24), (20, 40, 60)).save(user / "Local.png")
        Image.new("RGB", (32, 24), (60, 40, 20)).save(system / "5120x2880.png")
        (user / "Linked.png").symlink_to(system / "5120x2880.png")

        os.environ["RICE_WALLPAPER_ROOT"] = str(user)
        os.environ["RICE_WALLPAPER_SYSTEM_ROOTS"] = str(root / "system")
        os.environ["XDG_CACHE_HOME"] = str(root / "cache")
        rows = rice_wallpapers.wallpapers()
        # The symlink resolves to the same system image, so only one copy of it
        # survives; the real system file is not listed twice.
        assert len(rows) == 2, rows
        assert {row["name"] for row in rows} == {"Local", "Linked"}, rows
        assert all(row["folder"] == "." for row in rows), rows

        os.remove(user / "Linked.png")
        rows = rice_wallpapers.wallpapers()
        assert len(rows) == 2, rows
        system_rows = [row for row in rows if row["folder"] != "."]
        assert len(system_rows) == 1, rows
        assert system_rows[0]["folder"] == "System / Other", system_rows
        assert system_rows[0]["name"] == "Other 5120x2880", system_rows

        os.environ["RICE_WALLPAPER_SYSTEM_ROOTS"] = ""
        rows = rice_wallpapers.wallpapers()
        assert len(rows) == 1 and rows[0]["name"] == "Local", rows

        for key in ("RICE_WALLPAPER_ROOT", "RICE_WALLPAPER_SYSTEM_ROOTS", "XDG_CACHE_HOME"):
            os.environ.pop(key, None)


def main():
    check_nightlight()
    check_cycle_serialises()
    check_vim_theme()
    check_wallpapers()
    print("helper logic ok")


if __name__ == "__main__":
    main()
