#!/usr/bin/python3
"""Apply a saved display profile when a known display set connects.

Runs as a small user service. It listens to the Hyprland event socket, debounces
monitor changes, reads the `display_auto_profiles` setting and only applies a
profile whose connector identities exactly match the current set. The normal
20-second guard/Keep flow in rice-display is reused, then kept immediately.
"""
import json
import os
import re
import select
import socket
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
HELPER = HOME / ".local/bin/rice-display"
LOCK = HOME / ".local/bin/rice-lock"
sys.path.insert(0, os.environ.get("RICE_SETTINGS_LIB", str(HOME / ".local/share/rice")))
from rice_config import look  # noqa: E402


def log(message):
    print(time.strftime("%Y-%m-%d %H:%M:%S"), message, flush=True)


def run(*args):
    return subprocess.run([str(a) for a in args], capture_output=True, text=True, timeout=40)


def monitors():
    result = run("hyprctl", "monitors", "all", "-j")
    if result.returncode:
        return []
    try:
        value = json.loads(result.stdout)
        return value if isinstance(value, list) else []
    except ValueError:
        return []


def identity(monitor):
    return "|".join(str(monitor.get(key, "")) for key in ("name", "make", "model", "serial"))


def profiles():
    path = CONFIG / "hypr/rice/display-profiles.json"
    try:
        value = json.loads(path.read_text())
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def locked():
    try:
        result = run(LOCK, "status")
        if result.returncode:
            return True
        value = json.loads(result.stdout)
        return any(value.get(key, False) for key in ("active", "secure", "compositorLocked"))
    except (OSError, ValueError):
        return True


def same_layout(layout, active):
    if len(layout) != len(active):
        return False
    by_name = {value["name"]: value for value in active}
    for saved in layout:
        monitor = by_name.get(saved.get("output"))
        if monitor is None:
            return False
        mode = re.match(r"(\d+)x(\d+)@", str(saved.get("mode", "")))
        if mode and (int(mode.group(1)), int(mode.group(2))) != (int(monitor.get("width", 0)), int(monitor.get("height", 0))):
            return False
        if int(saved.get("x", 0)) != int(monitor.get("x", 0)):
            return False
        if int(saved.get("y", 0)) != int(monitor.get("y", 0)):
            return False
        if abs(float(saved.get("scale", 1)) - float(monitor.get("scale", 1))) > 1e-4:
            return False
        if int(saved.get("transform", 0)) != int(monitor.get("transform", 0)):
            return False
    return True


def apply_profile():
    if look().get("display_auto_profiles") is not True:
        return
    active = [monitor for monitor in monitors() if not monitor.get("disabled")]
    if len(active) < 2:
        return
    identities = {identity(monitor) for monitor in active}
    match = None
    for name, profile in sorted(profiles().items()):
        saved = profile.get("identities") or {}
        if set(saved.values()) == identities and set(saved.keys()) == {monitor["name"] for monitor in active}:
            match = (name, profile)
            break
    if not match:
        return
    name, profile = match
    layout = profile.get("layout") or []
    if not layout or same_layout(layout, active):
        return
    if locked():
        log("skipping " + name + ": session locked")
        return
    log("applying display profile " + name)
    result = run("/usr/bin/python3", HELPER, "apply-layout", json.dumps(layout))
    if result.returncode:
        log("apply failed: " + (result.stdout or result.stderr).strip())
        return
    keep = run("/usr/bin/python3", HELPER, "keep")
    if keep.returncode:
        log("keep failed: " + (keep.stdout or keep.stderr).strip())
        run("/usr/bin/python3", HELPER, "revert")


def event_socket():
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if signature:
        path = RUNTIME / "hypr" / signature / ".socket2.sock"
        if path.exists():
            return path
    candidates = sorted((RUNTIME / "hypr").glob("*/.socket2.sock"), key=lambda p: p.stat().st_mtime, reverse=True)
    return candidates[0] if candidates else RUNTIME / "hypr" / signature / ".socket2.sock"


def watch(stop=None):
    path = event_socket()
    due = time.monotonic() + 3
    while not (stop and stop.is_set()):
        try:
            connection = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            connection.settimeout(2)
            connection.connect(str(path))
            log("watching " + str(path))
        except OSError as error:
            log("waiting for compositor socket: " + str(error))
            if stop:
                if stop.wait(5):
                    return
            else:
                time.sleep(5)
            path = event_socket()
            continue
        buffer = b""
        while not (stop and stop.is_set()):
            timeout = max(0.2, min(2.0, due - time.monotonic())) if due else 2.0
            connection.settimeout(timeout)
            try:
                chunk = connection.recv(65536)
                if not chunk:
                    break
                buffer += chunk
                while b"\n" in buffer:
                    line, buffer = buffer.split(b"\n", 1)
                    event = line.decode("utf-8", "replace")
                    if event.startswith(("monitoradded", "monitorremoved", "configreloaded", "monitoraddedv2", "monitorremovedv2")):
                        due = time.monotonic() + 1.6
            except socket.timeout:
                pass
            except OSError:
                break
            if due and time.monotonic() >= due:
                due = 0
                try:
                    apply_profile()
                except Exception as error:  # keep the watcher alive
                    log("profile error: " + str(error))
        connection.close()
        if stop:
            if stop.wait(2):
                return
        else:
            time.sleep(2)


def main():
    if "--once" in sys.argv:
        apply_profile()
        return
    watch()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
