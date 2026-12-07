#!/usr/bin/python3
"""Headless boot and UI smoke test for the rice shell.

Starts a private nested Hyprland, boots this shell against an isolated copy of
look.json, exercises the settings/launcher/drawer routes, and fails on QML
errors, binding loops or stale schema output.
"""
import json
import subprocess
import sys
import time
from collections import Counter
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import preview  # noqa: E402

BAD = ("Binding loop", "Unable to assign", "Cannot assign", "is not a type",
       "TypeError", "ReferenceError", "is not defined", "Non-existent property")
IGNORE = ("pipewire", "network", "bluetooth", "upower", "powerprofiles",
          "portal", "rice-agent", "textinput", "virtual keyboard")


def status():
    return json.loads(preview.run_ipc("status"))


def settle(timeout=12):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        value = status()
        if not value.get("saving"):
            if value.get("settingsError"):
                raise AssertionError("settings error: " + value["settingsError"])
            return value
        time.sleep(0.15)
    raise AssertionError("settings never settled")


def solid_bar_edge_to_edge(geometry):
    """Return an error string when a solid bar does not reach both edges."""
    if geometry.get("style") != "solid":
        return None
    path = preview.capture("bar.png")
    image = Image.open(path).convert("RGB")
    width, height = image.size
    screen = max(1, geometry.get("screenWidth") or width)
    scale = width / screen
    y = max(1, min(height - 1, int((geometry.get("height") or 30) * scale / 2)))
    row = [image.getpixel((x, y)) for x in range(1, width - 1, 3)]
    buckets = Counter((r // 8, g // 8, b // 8) for r, g, b in row)
    mode = buckets.most_common(1)[0][0]
    def matches(pixel):
        return max(abs(pixel[i] - (mode[i] * 8 + 4)) for i in range(3)) <= 18
    if not matches(image.getpixel((1, y))):
        return "solid bar has a left wallpaper margin"
    if not matches(image.getpixel((width - 2, y))):
        return "solid bar has a right wallpaper margin"
    return None


def main():
    preview.start()
    failures = []
    try:
        preview.run_ipc("close")
        settle()
        time.sleep(0.4)
        geometry = status().get("barGeometry", {})
        if geometry.get("style") == "solid" and geometry.get("width") < geometry.get("screenWidth", 0):
            failures.append(f"solid bar width {geometry.get('width')} != screen {geometry.get('screenWidth')}")
        screenshot_error = solid_bar_edge_to_edge(geometry)
        if screenshot_error:
            failures.append(screenshot_error)
        for page in ("look", "wallpaper", "bar", "drawers", "launcher",
                     "styles", "widgets", "animations", "history", "colours"):
            preview.run_ipc("design", page)
            time.sleep(0.3)
            editor = status().get("editor")
            if not editor or editor.get("tab") != page:
                failures.append(f"design tab {page} did not open")
        preview.run_ipc("design", "wallpaper")
        time.sleep(1.2)
        wallpaper_editor = status().get("editor") or {}
        if wallpaper_editor.get("wallpapers", 0) < 1:
            failures.append("wallpaper library did not load the preview fixtures")
        for page in ("health", "agenda", "display", "sound", "notifications",
                     "power", "lock", "agents", "terminal", "shortcuts", "about"):
            preview.run_ipc("configure", page)
            time.sleep(0.25)
            if status().get("settingsPage") != page:
                failures.append(f"system page {page} did not open")
        preview.run_ipc("close")
        for mode in ("files", "settings", "calc", "all"):
            preview.run_ipc("launcherMode", mode)
            time.sleep(0.3)
            if status().get("launcher", {}).get("mode") != mode:
                failures.append(f"launcher mode {mode} did not open")
            preview.run_ipc("launcherClose")
            time.sleep(0.25)
        # Provider coverage through the test-only launcher query hook.
        def search(query, mode):
            preview.run_ipc("previewLauncher", query, mode)
            time.sleep(0.45)
            return json.loads(preview.run_ipc("launcherStatus"))

        for query, mode, minimum in (
                ("display", "settings", 1),
                ("lock", "actions", 1),
                ("rust", "web", 1),
                ("2+2", "calc", 1),
                ("echo hi", "commands", 1),
                ("Desktop", "apps", 0),
                ("look", "files", 1)):
            preview.run_ipc("launcher")
            time.sleep(0.3)
            found = search(query, mode)
            if found.get("results", 0) < minimum:
                failures.append(f"launcher provider {mode} returned {found.get('results', 0)} results for {query!r}")
            preview.run_ipc("launcherClose")
            time.sleep(0.2)
        # Per-monitor desktop widget surfaces: a second output plus a widget
        # assigned to all screens must produce a second layer surface.
        layout = json.loads((preview.HOME / ".config/rice/look.json").read_text())
        widgets = layout.get("desktop_widgets", [])
        if widgets:
            widgets[0]["monitor"] = "*"
            preview.run_ipc("previewPatch", json.dumps({"desktop_visible": True, "desktop_widgets": widgets}))
            settle()
            preview.run_hypr("output", "create", "headless")
            time.sleep(0.8)
            layers = json.loads(preview.run_hypr("layers", "-j"))
            count = sum(1 for levels in layers.values() for level in levels.get("levels", {}).values() for item in level
                        if item.get("namespace") == "rice-desktop-widgets")
            if count < 2:
                failures.append(f"desktop widgets mapped {count} surfaces for two screens")
        for drawer in ("settings", "media", "power"):
            preview.run_ipc("drawer", drawer)
            time.sleep(0.4)
            if status().get("drawer") != drawer:
                failures.append(f"drawer {drawer} did not open")
            preview.run_ipc("drawerClose")
            time.sleep(0.3)
        # Round-trip one setting through the real helper.
        preview.run_ipc("previewPatch", '{"bar_height": 39}')
        settle()
        saved = json.loads((preview.HOME / ".config/rice/look.json").read_text())
        if saved.get("bar_height") != 39:
            failures.append("settings apply did not persist bar_height")
        # Weather polling must stop when the module leaves the layout.
        layout = json.loads((preview.HOME / ".config/rice/look.json").read_text())["bar_layout"]
        layout["center"] = [item for item in layout["center"] if item != "weather"]
        layout["left"] = [item for item in layout["left"] if item != "weather"]
        layout["right"] = [item for item in layout["right"] if item != "weather"]
        preview.run_ipc("previewPatch", json.dumps({"bar_layout": layout}))
        settle()
        time.sleep(0.3)
        if status().get("weather", {}).get("active") is not False:
            failures.append("weather stayed active without a weather module")
        preview.run_ipc("close")
        log = preview.shell_log().replace("\x1b", "")
        bad = []
        for line in log.splitlines():
            if any(token in line for token in BAD) and not any(skip in line.lower() for skip in IGNORE):
                bad.append(line)
        if bad:
            failures.extend(["log: " + line for line in bad[:8]])
    finally:
        preview.stop(quiet=True)
    if failures:
        print("\n".join(failures), file=sys.stderr)
        return 1
    print("smoke ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
