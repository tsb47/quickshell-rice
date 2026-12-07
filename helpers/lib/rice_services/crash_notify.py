#!/usr/bin/python3
"""User notifier for the root crash spool; clicking Diagnose launches rice-agent."""
import json
from pathlib import Path
import shlex
import subprocess
import time

HOME = Path.home()
CRASHES = Path("/run/rice-agent/crashes.json")
SEEN = Path.home() / ".local/state/rice/agents/crash-notified.json"
AGENT = HOME / ".local/bin/rice-agent"
POLL = 2.0


def read_json(path, fallback):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return fallback


def save_seen(values):
    SEEN.parent.mkdir(parents=True, exist_ok=True)
    temp = SEEN.with_name(SEEN.name + ".tmp")
    temp.write_text(json.dumps(sorted(values)))
    temp.replace(SEEN)


def key(row):
    return f"{row.get('pid')}:{row.get('time')}:{row.get('signal')}"


def run(stop=None):
    seen = set(read_json(SEEN, []))
    first = not SEEN.exists()
    while not (stop and stop.is_set()):
        rows = read_json(CRASHES, [])
        if not isinstance(rows, list):
            rows = []
        changed = False
        for row in rows:
            identifier = key(row)
            if identifier in seen:
                continue
            seen.add(identifier)
            changed = True
            if first:
                continue
            try:
                title = "Process crashed: " + str(row.get("comm") or row.get("pid"))
                body = (str(row.get("signal") or "crash") + " · " + str(row.get("time") or "")
                        + "\nClick Diagnose to open OpenCode with the crash skill.")
                # Bound the wait: an ignored crash banner must not leave a
                # detached notify-send process resident for days. The timeout
                # reaps the child even if the daemon ignores expiry.
                notify = ["/usr/bin/timeout", "900", "/usr/bin/notify-send",
                          "-a", "Agents", "-i", "dialog-error",
                          "-A", "diagnose=Diagnose", "--wait",
                          "--expire-time=840000", title, body]
                script = ("out=$(" + " ".join(shlex.quote(part) for part in notify)
                          + '); [ "$out" = diagnose ] && exec '
                          + shlex.quote(str(AGENT)) + " crash " + str(int(row.get("pid"))))
                # Wait for the action in a child so one open notification never
                # blocks later crashes from being shown.
                subprocess.Popen(
                    ["/bin/sh", "-c", script],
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


if __name__ == "__main__":
    main()


def main():
    return run(None)
