"""Owned nested-compositor harness for the 2026-12 rice implementation.

Runs a private Hyprland (nested inside the live Wayland session) with a
headless output, a private session bus and a private XDG home, then starts the
staged shell from ./rice. Verbs: start | stop | restart | status | log | ipc.
Only recorded PIDs are signalled, and only after verifying their command line.
"""
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
WORK = Path(__file__).resolve().parent / ".work"
STATE = WORK / "preview-state.json"
SHELL = ROOT
HOME = WORK / "home"
RUNTIME = Path("/tmp/opencode/rn-impl")
REAL_HOME = Path.home()
NATIVE = REAL_HOME / ".local/share/ryoku-native"
HYPR_CONFIG = NATIVE / "preview/hyprland.lua"
BUS_CONF = NATIVE / "preview/bus.conf"
WORK.mkdir(parents=True, exist_ok=True)


def _boot():
    return Path("/proc/sys/kernel/random/boot_id").read_text().strip()


def _base_env():
    env = {
        "HOME": str(HOME),
        "XDG_CONFIG_HOME": str(HOME / ".config"),
        "XDG_CACHE_HOME": str(HOME / ".cache"),
        "XDG_STATE_HOME": str(HOME / ".local/state"),
        "XDG_DATA_HOME": str(HOME / ".local/share"),
        "XDG_RUNTIME_DIR": str(RUNTIME),
        "XDG_CURRENT_DESKTOP": "Hyprland",
        "XDG_SESSION_TYPE": "wayland",
        "WAYLAND_DISPLAY": f"/run/user/{os.getuid()}/{os.environ.get('WAYLAND_DISPLAY', 'wayland-1')}",
        "AQ_DRM_DEVICES": "/dev/null",
        "LIBSEAT_BACKEND": "logind",
        "HYPRLAND_NO_SD_VARS": "1",
        "HYPRLAND_NO_SD_NOTIFY": "1",
        "RYOKU_NATIVE_HEADLESS": "1",
        "QT_QPA_PLATFORM": "wayland",
        "QT_QUICK_CONTROLS_STYLE": "Basic",
        "QS_NO_RELOAD_POPUP": "1",
        "DBUS_SYSTEM_BUS_ADDRESS": f"unix:path={RUNTIME / 'no-system-bus'}",
        "PIPEWIRE_RUNTIME_DIR": str(RUNTIME),
        "PATH": f"{NATIVE}/bin:{REAL_HOME}/.local/bin:/usr/local/bin:/usr/bin:/bin",
        "QML_IMPORT_PATH": ":".join(str(p) for p in (
            NATIVE / "qml",
            NATIVE / "qt/usr/lib/x86_64-linux-gnu/qt6/qml",
            NATIVE / "runtime/shell/quickshell")),
        "LD_LIBRARY_PATH": str(NATIVE / "qt/usr/lib/x86_64-linux-gnu"),
    }
    return env


def _shell_env(env, signature):
    out = dict(env)
    out.update(
        HYPRLAND_INSTANCE_SIGNATURE=signature,
        WAYLAND_DISPLAY="wayland-1",
        QT_QPA_PLATFORM="wayland",
        RICE_STAGE_PREVIEW="1",
        RICE_STAGE_HELPER=str(REAL_HOME / ".local/bin/rice-stage"),
        RICE_SETTINGS_LIB=str(REAL_HOME / ".local/share/rice"),
        RICE_MODULE_FILE=str(SHELL / "bar-modules.json"),
        RICE_WALLPAPER_ROOT=str(WORK / "wallpapers"),
        RICE_WALLPAPER_SYSTEM_ROOTS="",
        RICE_SYSTEM_HELPER=str(Path.home() / ".local/bin/rice-system"),
        RICE_THEME_HELPER="/nonexistent",
    )
    return out


def _kill(pid, marker=None):
    try:
        cmdline = Path(f"/proc/{pid}/cmdline").read_bytes()
    except OSError:
        return
    if marker and marker.encode() not in cmdline:
        return
    try:
        os.kill(pid, signal.SIGTERM)
    except OSError:
        return


def _wait_socket(deadline):
    while time.monotonic() < deadline:
        if RUNTIME.joinpath("hypr").is_dir():
            for entry in RUNTIME.joinpath("hypr").iterdir():
                if (entry / ".socket.sock").is_socket():
                    return entry.name
        time.sleep(0.2)
    return None


def _fixtures():
    from PIL import Image
    folder = WORK / "wallpapers"
    folder.mkdir(parents=True, exist_ok=True)
    for index, colour in enumerate(((40, 80, 120), (150, 90, 40), (60, 120, 70)), start=1):
        target = folder / f"Preview {index}.png"
        if not target.exists():
            Image.new("RGB", (320, 180), colour).save(target)
    return folder


def start():
    stop(quiet=True)
    shutil.rmtree(RUNTIME, ignore_errors=True)
    _fixtures()
    HOME.mkdir(parents=True, exist_ok=True)
    for sub in (".config", ".cache", ".local/state", ".local/share"):
        (HOME / sub).mkdir(parents=True, exist_ok=True)
    RUNTIME.mkdir(parents=True, exist_ok=True)
    RUNTIME.chmod(0o700)

    bus_conf = RUNTIME / "bus.conf"
    bus_conf.write_text(BUS_CONF.read_text().replace("/tmp/opencode/rn", str(RUNTIME)))
    bus = subprocess.run([
        "dbus-daemon", "--config-file", str(bus_conf),
        "--print-address=1", "--print-pid=1", "--fork"],
        capture_output=True, text=True, check=True)
    address, bus_pid = bus.stdout.strip().splitlines()[:2]
    env = _base_env()
    env["DBUS_SESSION_BUS_ADDRESS"] = address.strip()

    hypr_log = (WORK / "hyprland.log").open("w")
    hypr = subprocess.Popen(["Hyprland", "--config", str(HYPR_CONFIG)], env=env,
                            stdout=hypr_log, stderr=subprocess.STDOUT,
                            start_new_session=True)
    signature = _wait_socket(time.monotonic() + 20)
    if not signature:
        _kill(hypr.pid)
        raise RuntimeError("nested Hyprland did not start:\n" + (WORK / "hyprland.log").read_text()[-3000:])
    hypr_env = dict(env, HYPRLAND_INSTANCE_SIGNATURE=signature)
    subprocess.run(["hyprctl", "output", "create", "headless"], env=hypr_env,
                   capture_output=True, text=True, timeout=10)
    monitors = {}
    for _ in range(40):
        probe = subprocess.run(["hyprctl", "monitors", "-j"], env=hypr_env,
                               capture_output=True, text=True)
        try:
            monitors = {m["name"]: m for m in json.loads(probe.stdout or "[]")}
        except ValueError:
            monitors = {}
        if any(name.startswith("HEADLESS") for name in monitors):
            break
        time.sleep(0.2)
    if not monitors:
        _kill(hypr.pid)
        raise RuntimeError("nested Hyprland has no monitors")

    target = HOME / ".config/rice/look.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(REAL_HOME / ".config/rice/look.json", target)
    if REAL_HOME.joinpath(".config/rice/theme/palette.json").exists():
        (HOME / ".config/rice/theme").mkdir(parents=True, exist_ok=True)
        shutil.copy2(REAL_HOME / ".config/rice/theme/palette.json",
                     HOME / ".config/rice/theme/palette.json")

    shell_env = _shell_env(env, signature)
    shell_log = (WORK / "shell.log").open("w")
    shell = subprocess.Popen(["qs", "-p", str(SHELL)], env=shell_env,
                             stdout=shell_log, stderr=subprocess.STDOUT,
                             start_new_session=True)
    STATE.write_text(json.dumps({"env": shell_env, "compositor": hypr.pid,
                                 "bus": int(bus_pid), "qs": shell.pid,
                                 "boot": _boot(), "signature": signature}))
    for _ in range(120):
        if shell.poll() is not None:
            raise RuntimeError("shell failed:\n" + (WORK / "shell.log").read_text()[-4000:])
        probe = subprocess.run(["qs", "-p", str(SHELL), "ipc", "call", "rice", "status"],
                               env=shell_env, capture_output=True, text=True)
        if probe.returncode == 0:
            print(probe.stdout.strip()[:600])
            return
        time.sleep(0.25)
    raise RuntimeError("shell never answered IPC:\n" + (WORK / "shell.log").read_text()[-4000:])


def stop(quiet=False):
    if not STATE.exists():
        return
    state = json.loads(STATE.read_text())
    if state.get("boot") == _boot():
        _kill(state["qs"], str(SHELL))
        _kill(state["compositor"], "Hyprland")
        _kill(state.get("bus", -1), "dbus-daemon")
    STATE.unlink()
    if not quiet:
        print("stopped")


def _state():
    return json.loads(STATE.read_text())


def run_ipc(*args):
    env = _state()["env"]
    p = subprocess.run(["qs", "-p", str(SHELL), "ipc", "call", "rice", *args],
                       env=env, capture_output=True, text=True, timeout=30)
    if p.returncode:
        raise SystemExit(p.stdout + p.stderr)
    return p.stdout.strip()


def shell_log():
    return (WORK / "shell.log").read_text(errors="replace")


def capture(name="screen.png"):
    path = WORK / name
    result = subprocess.run(["grim", str(path)], env=_state()["env"],
                            capture_output=True, text=True, timeout=20)
    if result.returncode:
        raise RuntimeError("grim failed: " + (result.stderr or result.stdout))
    return path


def run_hypr(*args):
    state = _state()
    env = dict(_state()["env"])
    p = subprocess.run(["hyprctl", *args], env=env, capture_output=True, text=True, timeout=30)
    return p.stdout.strip()


if __name__ == "__main__":
    verb = sys.argv[1] if len(sys.argv) > 1 else "start"
    if verb == "start":
        start()
    elif verb == "stop":
        stop()
    elif verb == "restart":
        stop(quiet=True)
        start()
    elif verb == "status":
        print(run_ipc("status"))
    elif verb == "log":
        print((WORK / "shell.log").read_text(errors="replace"))
    elif verb == "hyprlog":
        print((WORK / "hyprland.log").read_text(errors="replace"))
    elif verb == "ipc":
        print(run_ipc(*sys.argv[2:]))
    elif verb == "hypr":
        print(run_hypr(*sys.argv[2:]))
    else:
        raise SystemExit("usage: preview.py start|stop|restart|status|log|ipc|hypr")
