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
from pathlib import Path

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


def main():
    preview.start()
    failures = []
    try:
        preview.run_ipc("close")
        settle()
        for page in ("look", "wallpaper", "bar", "drawers", "launcher",
                     "styles", "widgets", "animations", "history", "colours"):
            preview.run_ipc("design", page)
            time.sleep(0.3)
            editor = status().get("editor")
            if not editor or editor.get("tab") != page:
                failures.append(f"design tab {page} did not open")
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
        for drawer in ("settings", "media", "power"):
            preview.run_ipc("drawer", drawer)
            time.sleep(0.4)
            if status().get("drawer") != drawer:
                failures.append(f"drawer {drawer} did not open")
            preview.run_ipc("drawerClose")
            time.sleep(0.3)
        # A solid bar must span the full logical screen width. Layout created
        # before look.json loaded used to leave floating margins behind.
        geometry = status().get("barGeometry", {})
        if geometry.get("style") == "solid" and geometry.get("width") < geometry.get("screenWidth", 0):
            failures.append(f"solid bar width {geometry.get('width')} != screen {geometry.get('screenWidth')}")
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
