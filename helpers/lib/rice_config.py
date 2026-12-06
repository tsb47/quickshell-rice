"""Shared look.json access for the rice helper scripts.

Scripts import this after adding ``~/.local/share/rice`` to sys.path (or set
RICE_SETTINGS_LIB to a checkout). rice_settings.py remains the single schema
and validation module; this is the thin read/write facade for helpers that only
need the current settings.
"""
import json

from rice_settings import CONFIG, atomic_write, read_config

look_path = CONFIG


def look():
    return read_config()


def save(value):
    atomic_write(CONFIG, json.dumps(value, indent=2) + "\n")
