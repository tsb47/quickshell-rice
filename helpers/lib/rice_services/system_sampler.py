"""On-demand system sampler served over a Unix socket.

The shell connects only while a system widget or page is visible. With no
clients the sampler is completely idle; each client can request its own
interval.
"""
import json
from pathlib import Path
import select
import shutil
import socket
import sys
import time

from rice_services.common import RUNTIME


def cpu_ticks():
    values = [int(v) for v in Path("/proc/stat").read_text().splitlines()[0].split()[1:9]]
    return sum(values), values[3] + values[4]


def snapshot(previous=None):
    ticks = cpu_ticks()
    cpu = None
    if previous and ticks[0] > previous[0]:
        cpu = round(100 * (1 - (ticks[1] - previous[1]) / (ticks[0] - previous[0])), 1)
    memory = {line.split(":")[0]: int(line.split()[1]) * 1024
              for line in Path("/proc/meminfo").read_text().splitlines()
              if line.startswith(("MemTotal:", "MemAvailable:"))}
    used = memory["MemTotal"] - memory["MemAvailable"]
    disk = shutil.disk_usage("/")
    temperature = None
    for path in Path("/sys/class/thermal").glob("thermal_zone*/temp"):
        try:
            value = float(path.read_text()) / 1000
            if 0 < value < 150:
                temperature = max(temperature or value, value)
        except (OSError, ValueError):
            pass
    return {
        "cpu": cpu,
        "memory": round(used / memory["MemTotal"] * 100, 1),
        "memoryUsed": round(used / 2 ** 30, 1),
        "memoryTotal": round(memory["MemTotal"] / 2 ** 30, 1),
        "disk": round(disk.used / disk.total * 100, 1),
        "diskUsed": round(disk.used / 2 ** 30),
        "diskTotal": round(disk.total / 2 ** 30),
        "temperature": round(temperature) if temperature else None,
        "uptime": int(float(Path("/proc/uptime").read_text().split()[0])),
    }, ticks


def run(stop, path=None):
    path = Path(path) if path else RUNTIME / "system.sock"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.unlink(missing_ok=True)
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.setblocking(False)
    server.bind(str(path))
    server.listen(8)
    clients = {}
    previous = None
    due = 0

    def drop(client):
        clients.pop(client, None)
        try:
            client.close()
        except OSError:
            pass

    try:
        while not stop.is_set():
            now = time.monotonic()
            if clients and (due == 0 or now >= due):
                data, previous = snapshot(previous)
                payload = (json.dumps(data) + "\n").encode()
                for client in list(clients):
                    try:
                        client.sendall(payload)
                    except OSError:
                        drop(client)
                due = now + min(client["interval"] for client in clients.values()) if clients else 0
            timeout = 0.5
            if clients:
                timeout = max(0.02, min(0.5, due - time.monotonic()))
            try:
                readable, _, _ = select.select([server, *clients], [], [], timeout)
            except OSError:
                continue
            for source in readable:
                if source is server:
                    try:
                        client, _ = server.accept()
                    except OSError:
                        continue
                    client.setblocking(False)
                    clients[client] = {"interval": 3, "buffer": bytearray()}
                    due = 0
                    continue
                try:
                    chunk = source.recv(4096)
                except OSError:
                    chunk = b""
                if not chunk:
                    drop(source)
                    continue
                clients[source]["buffer"] += chunk
                buffer = clients[source]["buffer"]
                while b"\n" in buffer:
                    line, _, rest = buffer.partition(b"\n")
                    buffer[:] = rest
                    try:
                        message = json.loads(line)
                    except ValueError:
                        continue
                    if isinstance(message, dict) and "interval" in message:
                        try:
                            clients[source]["interval"] = max(2, min(15, int(message["interval"])))
                        except (TypeError, ValueError):
                            pass
                        due = 0
    finally:
        for client in list(clients):
            drop(client)
        server.close()
        path.unlink(missing_ok=True)


def cli(argv):
    watch = bool(argv) and argv[0] == "watch"
    interval = max(2, min(15, int(argv[1]))) if watch and len(argv) > 1 else 3
    previous = None
    try:
        while True:
            data, previous = snapshot(previous)
            print(json.dumps(data), flush=True)
            if not watch:
                break
            time.sleep(interval)
    except (BrokenPipeError, KeyboardInterrupt):
        pass
    return 0


if __name__ == "__main__":
    sys.exit(cli(sys.argv[1:]))
