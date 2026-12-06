#!/usr/bin/python3
"""Schema drift tests: the Python defaults, clean(), and Schema.js must agree."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
LIB = Path(os.environ.get("RICE_SETTINGS_LIB", Path.home() / ".local/share/rice"))
os.environ["RICE_MODULE_FILE"] = str(ROOT / "bar-modules.json")


def js_defaults():
    source = (ROOT / "Schema.js").read_text().replace(".pragma library", "", 1)
    script = ("const fs=require('fs');"
              "const m={exports:{}};"
              "new Function('module','exports',process.env.SRC+';module.exports=defaults')(m,m.exports);"
              "process.stdout.write(JSON.stringify(m.exports));")
    out = subprocess.run(["node", "-e", script], env=dict(os.environ, SRC=source),
                         capture_output=True, text=True, check=True)
    return json.loads(out.stdout)


def main():
    sys.path.insert(0, str(LIB))
    import rice_settings as s
    failures = []
    pristine = s.defaults()
    with tempfile.TemporaryDirectory() as folder:
        old = s.CONFIG
        try:
            s.CONFIG = Path(folder) / "look.json"
            cleaned = s.clean({})
        finally:
            s.CONFIG = old
    if pristine != cleaned:
        failures.append("clean({}) on a fresh profile != defaults()")
        for key in sorted(set(pristine) | set(cleaned)):
            if pristine.get(key) != cleaned.get(key):
                failures.append(f"  {key}: defaults={pristine.get(key)!r} clean={cleaned.get(key)!r}")
    generated = js_defaults()
    if pristine != generated:
        failures.append("Schema.js defaults != rice_settings.defaults()")
        for key in sorted(set(pristine) | set(generated)):
            if pristine.get(key) != generated.get(key):
                failures.append(f"  {key}: python={pristine.get(key)!r} qml={generated.get(key)!r}")
    with tempfile.TemporaryDirectory() as folder:
        old = s.CONFIG
        try:
            s.CONFIG = Path(folder) / "look.json"
            once = s.clean({})
            twice = s.clean(once)
        finally:
            s.CONFIG = old
    if once != twice:
        failures.append("clean() is not idempotent")
    modules = json.loads((ROOT / "bar-modules.json").read_text())
    if modules != s.module_defaults():
        failures.append("bar-modules.json != rice_settings.module_defaults()")
    if failures:
        print("\n".join(failures), file=sys.stderr)
        return 1
    print(f"schema ok ({len(pristine)} keys)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
