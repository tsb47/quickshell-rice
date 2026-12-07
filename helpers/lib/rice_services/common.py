"""Shared runtime paths and small utilities for the rice background services."""
import json
import os
import time
from pathlib import Path

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")) / "rice"
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "rice"
LOG = STATE / "rice-watch.log"


def log(message):
    """Append one line to the supervisor log, keeping it bounded."""
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        if LOG.exists() and LOG.stat().st_size > 262144:
            LOG.write_text("")
        with LOG.open("a") as stream:
            stream.write(time.strftime("%Y-%m-%d %H:%M:%S ") + str(message) + "\n")
    except OSError:
        pass


def read_json(path, fallback):
    try:
        value = json.loads(Path(path).read_text())
        return value
    except (OSError, ValueError):
        return fallback


def atomic_json(path, value, mode=0o600):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    with temporary.open("w") as stream:
        stream.write(json.dumps(value, indent=2) + "\n")
        stream.flush()
        os.fsync(stream.fileno())
    os.chmod(temporary, mode)
    os.replace(temporary, path)
