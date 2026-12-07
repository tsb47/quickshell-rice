"""Event-driven wallpaper/theme synchronisation.

Watches look.json and the awww cache so wallpaper changes and settings edits are
applied immediately, with a slow reconciliation pass as a safety net.
"""
import ctypes
import json
import os
from pathlib import Path
import select
import struct
import time


def watch(engine, stop=None):
    libc = ctypes.CDLL(None, use_errno=True)
    libc.inotify_init1.argtypes = [ctypes.c_int]
    libc.inotify_init1.restype = ctypes.c_int
    libc.inotify_add_watch.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_uint32]
    libc.inotify_add_watch.restype = ctypes.c_int
    fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
    if fd < 0:
        raise OSError(ctypes.get_errno(), "Could not start the wallpaper watcher")
    watches = {}
    cache = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "awww"

    def attach():
        directories = [engine.look.parent]
        if cache.exists():
            directories += [cache] + [p for p in cache.rglob("*") if p.is_dir()]
        for directory in directories:
            if str(directory) in watches.values():
                continue
            wd = libc.inotify_add_watch(fd, os.fsencode(directory),
                                        0x00000008 | 0x00000080 | 0x00000100 | 0x00000800)
            if wd >= 0:
                watches[wd] = str(directory)

    attach()
    pending = False
    try:
        initial = engine.apply(sync_look=True)
        pending = initial.get("deferred", False)
    except Exception as error:  # noqa: BLE001 - keep watching after a bad wallpaper
        print("Initial colour sync:", error, flush=True)
    next_sync = time.monotonic() + 30
    try:
        while not (stop and stop.is_set()):
            readable, _, _ = select.select([fd], [], [], 1.0)
            sync = False
            needed = False
            if readable:
                deadline = time.monotonic() + .35
                while True:
                    try:
                        data = os.read(fd, 65536)
                    except BlockingIOError:
                        data = b""
                    offset = 0
                    while offset + 16 <= len(data):
                        wd, mask, _cookie, length = struct.unpack_from("iIII", data, offset)
                        offset += 16
                        name = os.fsdecode(data[offset:offset + length].split(b"\0", 1)[0])
                        offset += length
                        folder = watches.get(wd, "")
                        if folder == str(engine.look.parent):
                            needed = needed or name == "look.json"
                        elif folder.startswith(str(cache)):
                            needed = True
                            sync = True
                        if mask & 0x00008000:
                            watches.pop(wd, None)
                    if time.monotonic() >= deadline:
                        break
                    select.select([fd], [], [], max(0, deadline - time.monotonic()))
                attach()
            if not needed and time.monotonic() >= next_sync:
                needed = True
                sync = True
            if not needed:
                continue
            try:
                result = engine.apply(sync_look=sync)
                pending = result.get("deferred", False) or result.get("stale", False)
                next_sync = time.monotonic() + (5 if pending else 30)
                if result.get("changedFiles"):
                    print(json.dumps(result), flush=True)
            except Exception as error:  # noqa: BLE001 - keep the watcher alive
                print("Colour sync failed:", error, flush=True)
                pending = False
                next_sync = time.monotonic() + 30
    finally:
        os.close(fd)


def run(stop):
    from rice_theme import ThemeEngine
    watch(ThemeEngine(), stop)
