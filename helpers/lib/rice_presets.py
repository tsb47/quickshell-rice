"""Preset save/load/inspect helpers for rice-stage."""
import json
from pathlib import Path
import re

from rice_settings import CONFIG, atomic_write, clean

EXCLUDED = (
    "power_auto_low_battery", "lock_minutes", "audio_auto_headphones",
    "fetch_enabled", "fetch_compact", "wallpaper_recent", "wallpaper_favourites",
)


def folder():
    return CONFIG.parent / "presets"


def names():
    return [path.stem for path in sorted(folder().glob("*.json"))]


def path_for(verb, name):
    if verb in ("save-preset", "load-preset", "inspect-preset"):
        if not re.fullmatch(r"[\w -]{1,60}", name):
            raise ValueError("Use a short name containing letters, numbers, spaces or hyphens.")
        return folder() / (name + ".json")
    return Path(name).expanduser()


def filtered(values):
    return {key: value for key, value in values.items() if key not in EXCLUDED}


def save(path):
    values = filtered(clean({}))
    atomic_write(path, json.dumps(values, indent=2))
    return {"ok": True, "message": "Preset saved", "path": str(path)}


def load(path):
    return filtered(json.loads(path.read_text()))


def inspect(current, values):
    normalized = clean(values)
    patch = {key: normalized[key] for key in values if key in normalized and normalized[key] != current[key]}
    return {
        "ok": True,
        "values": patch,
        "message": f"{len(patch)} settings differ",
        "changes": [{"key": key, "before": current[key], "after": value} for key, value in patch.items()],
    }
