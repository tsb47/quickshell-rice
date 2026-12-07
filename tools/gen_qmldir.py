#!/usr/bin/python3
"""Generate the local QML module manifest used by qmllint.

Lists every root-level QML component and marks `pragma Singleton` files so
qmllint can resolve local types and their properties.
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "qmldir"


def render():
    lines = []
    for path in sorted(ROOT.glob("*.qml")):
        singleton = "pragma Singleton" in path.read_text(errors="replace")
        lines.append(("singleton " if singleton else "") + f"{path.stem} 1.0 {path.name}")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    text = render()
    if "--check" in sys.argv:
        if not TARGET.exists() or TARGET.read_text() != text:
            print("qmldir is stale; run tools/gen_qmldir.py", file=sys.stderr)
            sys.exit(1)
        sys.exit(0)
    TARGET.write_text(text)
    print(f"wrote {TARGET} ({text.count(chr(10))} entries)")
