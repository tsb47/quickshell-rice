#!/usr/bin/python3
"""Compile every Python rice helper (skipping the bundled binary)."""
from pathlib import Path
import py_compile
import sys

BIN = Path.home() / ".local/bin"
failures = []
for path in sorted(BIN.glob("rice-*")):
    if "bak" in path.name or path.name == "rice-lock-info":
        continue
    try:
        if path.read_bytes()[:2] != b"#!":
            continue
        head = path.read_text(errors="replace").splitlines()[0]
        if "python" not in head:
            continue
        py_compile.compile(str(path), doraise=True)
    except Exception as error:  # noqa: BLE001 - report and continue
        failures.append(f"{path.name}: {error}")
LIB = Path.home() / ".local/share/rice"
for path in sorted((LIB / "rice_services").glob("*.py")) + [LIB / "rice_watch.py"]:
    try:
        py_compile.compile(str(path), doraise=True)
    except Exception as error:  # noqa: BLE001
        failures.append(f"{path.relative_to(LIB)}: {error}")
if failures:
    print("\n".join(failures), file=sys.stderr)
    sys.exit(1)
print("helpers ok")
