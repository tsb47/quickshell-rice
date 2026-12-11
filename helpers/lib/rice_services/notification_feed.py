"""Mirror SwayNC's notification stream for the bar over a Unix socket.

SwayNC still owns org.freedesktop.Notifications. This service eavesdrops on its
D-Bus traffic, keeps a small history in tmpfs and pushes JSON lines to every
connected shell. A short busctl failure is retried without losing the history.
"""
import json
import os
import select
import socket
import subprocess
import threading
import time
from pathlib import Path

from rice_services.common import RUNTIME

IFACE = "org.freedesktop.Notifications"
LIMIT = 24
STATE = RUNTIME / "notification-recent.json"


def load_history():
    try:
        data = json.loads(STATE.read_text())
    except Exception:
        return []
    if not isinstance(data, list):
        return []
    return [e for e in data if isinstance(e, dict) and e.get("event") == "upsert"][:LIMIT]


def save_history(items):
    try:
        STATE.parent.mkdir(parents=True, exist_ok=True)
        temporary = STATE.with_suffix(".tmp")
        temporary.write_text(json.dumps(items[:LIMIT], ensure_ascii=False))
        os.chmod(temporary, 0o600)
        temporary.replace(STATE)
    except Exception:
        pass


def forget(items, notification_id):
    items[:] = [e for e in items if e.get("id") != notification_id]


def remember(items, entry):
    current = entry.get("id")
    replaced = entry.get("replacesId")
    items[:] = [e for e in items if e.get("id") not in (current, replaced)]
    items.insert(0, entry)
    del items[LIMIT:]


def urgency_of(hints):
    value = (hints or {}).get("urgency")
    if isinstance(value, dict):
        value = value.get("data", 1)
    try:
        return int(value)
    except Exception:
        return 1


def hint_int(hints, name):
    value = (hints or {}).get(name)
    if isinstance(value, dict):
        value = value.get("data", value.get("value"))
    try:
        return int(value)
    except Exception:
        return 0


def actions_of(values):
    raw = values[5] if len(values) > 5 else []
    if not isinstance(raw, list):
        return []
    actions = []
    for index in range(0, len(raw) - 1, 2):
        identifier = str(raw[index] or "")
        label = str(raw[index + 1] or "")
        if identifier and label:
            actions.append({"id": identifier, "label": label})
    return actions


def payload(message):
    data = (message.get("payload") or {}).get("data") or []
    return data if isinstance(data, list) else []


class Feed:
    def __init__(self, stdout=False):
        self.stdout = stdout
        self.history = load_history()
        self.clients = set()
        self.server = None
        self.child = None
        self.clear_requested = threading.Event()
        self.pending = {}

    def broadcast(self, entry):
        data = (json.dumps(entry, ensure_ascii=False) + "\n").encode()
        if self.stdout:
            try:
                os.write(1, data)
            except OSError:
                pass
            return
        for client in list(self.clients):
            try:
                client.sendall(data)
            except OSError:
                self.drop(client)

    def drop(self, client):
        self.clients.discard(client)
        try:
            client.close()
        except OSError:
            pass

    def accept(self):
        try:
            client, _ = self.server.accept()
        except OSError:
            return
        client.setblocking(False)
        self.clients.add(client)
        # Oldest first so the newest entry lands on top in the bar.
        for entry in reversed(self.history):
            try:
                client.sendall((json.dumps(entry, ensure_ascii=False) + "\n").encode())
            except OSError:
                self.drop(client)
                return

    def request_clear(self):
        self.clear_requested.set()

    def clear(self):
        self.clear_requested.clear()
        self.history.clear()
        try:
            STATE.unlink(missing_ok=True)
        except OSError:
            pass
        save_history(self.history)
        self.broadcast({"event": "clear"})

    def consume(self, message):
        kind = message.get("type")
        iface = message.get("interface")
        member = message.get("member")
        if kind == "method_call" and iface == IFACE and member == "Notify":
            values = payload(message)
            if len(values) < 5:
                return
            hints = values[6] if len(values) > 6 and isinstance(values[6], dict) else {}
            self.pending[(message.get("sender"), message.get("cookie"))] = {
                "appName": str(values[0] or "Notification"),
                "summary": str(values[3] or values[0] or "Notification"),
                "body": str(values[4] or ""),
                "urgency": urgency_of(hints),
                "actions": actions_of(values),
                "crashPid": hint_int(hints, "x-rice-crash-pid"),
                "replacesId": int(values[1] or 0),
                "timestamp": int(time.time() * 1000),
            }
        elif kind == "method_call" and iface == IFACE and member == "CloseNotification":
            values = payload(message)
            if values:
                forget(self.history, values[0])
                save_history(self.history)
                self.broadcast({"event": "remove", "id": values[0]})
        elif kind == "method_return":
            key = (message.get("destination"), message.get("reply_cookie"))
            entry = self.pending.pop(key, None)
            values = payload(message)
            if entry is not None and values:
                entry.update(event="upsert", id=values[0])
                remember(self.history, entry)
                save_history(self.history)
                self.broadcast(entry)
        elif kind == "signal" and iface == IFACE and member == "NotificationClosed":
            values = payload(message)
            if values:
                forget(self.history, values[0])
                save_history(self.history)
                self.broadcast({"event": "remove", "id": values[0]})

    def start_monitor(self):
        self.pending = {}
        try:
            self.child = subprocess.Popen(
                ["busctl", "--user", "monitor", "--json=short", IFACE],
                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        except OSError:
            self.child = None
            return False
        os.set_blocking(self.child.stdout.fileno(), False)
        return True

    def stop_monitor(self):
        if self.child is None:
            return
        try:
            self.child.terminate()
            self.child.wait(timeout=2)
        except (OSError, subprocess.TimeoutExpired):
            try:
                self.child.kill()
            except OSError:
                pass
        self.child = None

    def run(self, stop):
        if not self.stdout:
            path = RUNTIME / "notifications.sock"
            path.parent.mkdir(parents=True, exist_ok=True)
            path.unlink(missing_ok=True)
            self.server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            self.server.setblocking(False)
            self.server.bind(str(path))
            self.server.listen(8)
        buffer = b""
        try:
            while not stop.is_set():
                if self.clear_requested.is_set():
                    self.clear()
                if self.child is None or self.child.poll() is not None:
                    self.stop_monitor()
                    if not self.start_monitor():
                        if stop.wait(2):
                            break
                        continue
                    buffer = b""
                sockets = [self.child.stdout]
                if self.server is not None:
                    sockets.append(self.server)
                try:
                    readable, _, _ = select.select(sockets, [], [], 0.5)
                except OSError:
                    continue
                for source in readable:
                    if source is self.server:
                        self.accept()
                        continue
                    try:
                        chunk = os.read(source.fileno(), 65536)
                    except OSError:
                        chunk = b""
                    if not chunk:
                        self.stop_monitor()
                        break
                    buffer += chunk
                    while b"\n" in buffer:
                        line, _, rest = buffer.partition(b"\n")
                        buffer = rest
                        line = line.strip()
                        if not line:
                            continue
                        try:
                            message = json.loads(line)
                        except ValueError:
                            continue
                        if isinstance(message, dict):
                            self.consume(message)
                if self.clear_requested.is_set():
                    self.clear()
        finally:
            self.stop_monitor()
            for client in list(self.clients):
                self.drop(client)
            if self.server is not None:
                try:
                    self.server.close()
                except OSError:
                    pass
                try:
                    (RUNTIME / "notifications.sock").unlink(missing_ok=True)
                except OSError:
                    pass


def run(stop=None):
    if stop is None:
        stop = threading.Event()
    feed = Feed()
    feed.run(stop)


def standalone():
    """Compatibility mode: stream JSON lines to stdout (used by rice-notification-feed)."""
    import signal
    feed = Feed(stdout=True)

    def clear(signum=None, frame=None):
        feed.request_clear()

    signal.signal(signal.SIGUSR1, clear)
    for entry in reversed(feed.history):
        feed.broadcast(entry)
    feed.run(threading.Event())


if __name__ == "__main__":
    standalone()
