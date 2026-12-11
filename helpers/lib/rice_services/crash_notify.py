#!/usr/bin/python3
"""User notifier for the root crash spool; clicking Diagnose launches rice-agent."""
import json
from pathlib import Path
import subprocess
import sys
import time

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from rice_services.common import STATE, atomic_json, read_json

HOME = Path.home()
CRASHES = Path("/run/rice-agent/crashes.json")
SEEN = STATE / "agents/crash-notified.json"
MUTED = STATE / "agents/crash-muted.json"
AGENT = HOME / ".local/bin/rice-agent"
POLL = 2.0


def save_seen(values):
    SEEN.parent.mkdir(parents=True, exist_ok=True)
    temp = SEEN.with_name(SEEN.name + ".tmp")
    temp.write_text(json.dumps(sorted(values)))
    temp.replace(SEEN)


def key(row):
    return f"{row.get('pid')}:{row.get('time')}:{row.get('signal')}"


def program_name(row):
    """The bare name a mute is keyed on: binary basename, else the process name."""
    executable = str(row.get("exe") or "")
    if executable.endswith(" (deleted)"):
        executable = executable[: -len(" (deleted)")]
    name = Path(executable).name if executable else ""
    return name or str(row.get("comm") or "")


def mute_key(value):
    """Reduce a program given as a path or a name to the key used for crashes."""
    name = str(value or "").strip().strip("'\"")
    if name.endswith(" (deleted)"):
        name = name[: -len(" (deleted)")]
    name = name.rstrip("/").rsplit("/", 1)[-1]
    if not name or len(name) > 255 or any(ord(character) < 32 for character in name):
        return ""
    return name


def muted_names():
    values = read_json(MUTED, [])
    return [str(value) for value in values] if isinstance(values, list) else []


def set_muted(value, enabled):
    """Mute or unmute one program. Mutes are bare basenames, case-insensitive."""
    name = mute_key(value)
    if not name:
        raise ValueError("Give a program to mute, for example: rice-agent crash-mute matugen")
    names = muted_names()
    folded = name.casefold()
    present = any(existing.casefold() == folded for existing in names)
    if enabled and not present:
        names.append(name)
    elif not enabled and present:
        names = [existing for existing in names if existing.casefold() != folded]
    atomic_json(MUTED, sorted(names, key=str.casefold))
    return {"ok": True, "program": name, "changed": present != enabled, "muted": enabled}


def clear_muted():
    atomic_json(MUTED, [])
    return {"ok": True, "programs": []}


def is_muted(row, names=None):
    muted = {str(name).casefold() for name in (muted_names() if names is None else names)}
    return program_name(row).casefold() in muted


def fallback_notify(title, body):
    """Last resort: the notification still appears, just without an action."""
    try:
        subprocess.Popen(
            ["/usr/bin/timeout", "900", "/usr/bin/notify-send",
             "-a", "Agents", "-i", "dialog-error",
             "--expire-time=840000", title, body],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL, start_new_session=True,
        )
    except OSError:
        pass


def show_notification(pid, title, body, timeout=900):
    """Show one crash banner and wait for its Diagnose action.

    notify-send strips actions when its GetCapabilities call is denied (the
    AppArmor profile on this host does exactly that), so call libnotify in this
    small helper process instead. libnotify receives the daemon's ActionInvoked
    signal and runs the callback below.
    """
    try:
        import gi

        gi.require_version("Notify", "0.7")
        from gi.repository import GLib, Notify
    except Exception:
        fallback_notify(title, body)
        return 0
    if not Notify.init("Agents"):
        fallback_notify(title, body)
        return 0

    loop = GLib.MainLoop()
    notification = Notify.Notification.new(title, body, "dialog-error")
    notification.set_hint("x-rice-crash-pid", GLib.Variant("i", int(pid)))

    def on_action(_notification, action, _data=None):
        if action == "diagnose":
            try:
                subprocess.Popen(
                    [str(AGENT), "crash", str(int(pid))],
                    stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL, start_new_session=True,
                )
            except OSError:
                pass
        loop.quit()

    def on_closed(_notification, _data=None):
        loop.quit()

    notification.add_action("diagnose", "Diagnose", on_action, None)
    notification.connect("closed", on_closed)

    def expire():
        loop.quit()
        return False

    GLib.timeout_add_seconds(timeout, expire)
    try:
        if not notification.show():
            loop.quit()
        loop.run()
    finally:
        try:
            Notify.uninit()
        except Exception:
            pass
    return 0


def run(stop=None):
    seen = set(read_json(SEEN, []))
    first = not SEEN.exists()
    while not (stop and stop.is_set()):
        rows = read_json(CRASHES, [])
        if not isinstance(rows, list):
            rows = []
        muted = {str(name).casefold() for name in muted_names()}
        changed = False
        for row in rows:
            identifier = key(row)
            if identifier in seen:
                continue
            seen.add(identifier)
            changed = True
            # Muted programs still enter the seen set, so unmuting never fires a
            # banner for a crash that happened while it was silenced.
            if first or program_name(row).casefold() in muted:
                continue
            try:
                pid = int(row.get("pid") or 0)
                if pid <= 0:
                    continue
                title = "Process crashed: " + str(row.get("comm") or pid)
                body = (str(row.get("signal") or "crash") + " · " + str(row.get("time") or "")
                        + "\nClick Diagnose to open OpenCode with the crash skill.")
                # Keep the wait in a child so one open notification never blocks
                # later crashes. The child also carries the crash PID as a hint
                # so the bar mirror can offer the same action without having to
                # parse free-form notification text.
                subprocess.Popen(
                    [sys.executable, str(Path(__file__).resolve()),
                     "--notify", str(pid), title, body],
                    stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL, start_new_session=True,
                )
            except (OSError, ValueError, subprocess.SubprocessError):
                pass
        if changed:
            save_seen(seen)
        first = False
        if stop:
            stop.wait(POLL)
        else:
            time.sleep(POLL)


def main(argv=None):
    args = list(sys.argv[1:] if argv is None else argv)
    if args and args[0] == "--notify":
        if len(args) < 4:
            return 2
        try:
            pid = int(args[1])
        except ValueError:
            return 2
        return show_notification(pid, args[2], args[3])
    return run(None)


if __name__ == "__main__":
    sys.exit(main())
