#!/usr/bin/python3
"""Regenerate the QML defaults block in Schema.js from rice_settings.py.

Usage:
    python3 tools/gen_schema.py           # rewrite Schema.js
    python3 tools/gen_schema.py --check   # exit 1 if Schema.js is stale
"""
import json
import os
import re
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
LIB = Path(os.environ.get("RICE_SETTINGS_LIB", Path.home() / ".local/share/rice"))
os.environ.setdefault("RICE_MODULE_FILE", str(ROOT / "bar-modules.json"))
sys.path.insert(0, str(LIB))
from rice_settings import BAR_TYPES, DESKTOP_TYPES, defaults  # noqa: E402

SCHEMA = ROOT / "Schema.js"


COMMENT = "// Generated from rice_settings.py by tools/gen_schema.py. Do not edit by hand."


def render(text):
    body = json.dumps(defaults(), indent=4, ensure_ascii=False)
    text = re.sub(r"^var barTypes = .*;$", "var barTypes = " + json.dumps(BAR_TYPES) + ";", text, count=1, flags=re.M)
    text = re.sub(r"^var desktopTypes = .*;$", "var desktopTypes = " + json.dumps(DESKTOP_TYPES) + ";", text, count=1, flags=re.M)
    block = COMMENT + "\n" + "var defaults = " + body + ";"
    start = text.index("var defaults = ")
    depth = 0
    end = None
    for index in range(start + len("var defaults = "), len(text)):
        char = text[index]
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                end = index + 1
                break
    if end is None or text[end:end + 1] != ";":
        raise SystemExit("could not find the defaults object in Schema.js")
    prefix = text[:start]
    if prefix.endswith(COMMENT + "\n"):
        prefix = prefix[:-len(COMMENT) - 1]
    return prefix + block + text[end + 1:]


def main():
    current = SCHEMA.read_text()
    updated = render(current)
    if "--check" in sys.argv:
        if current != updated:
            print("Schema.js defaults are stale; run: python3 tools/gen_schema.py", file=sys.stderr)
            return 1
        return 0
    SCHEMA.write_text(updated)
    print("updated", SCHEMA)
    return 0


if __name__ == "__main__":
    sys.exit(main())
