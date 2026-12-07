"""One supervised process for the persistent rice background services.

Replaces the separate theme, power, audio, display, crash, system-sampler and
notification processes. Power and audio share one GLib loop; the remaining
services run in small daemon threads. Each service still has a standalone
``rice-*`` command, so behaviour and debugging stay modular.
"""
import fcntl
import json
import os
from pathlib import Path
import signal
import sys
import threading

sys.path.insert(0, os.environ.get("RICE_SETTINGS_LIB", str(Path.home() / ".local/share/rice")))

from rice_services.common import RUNTIME, log  # noqa: E402

SERVICES = ("theme", "power", "audio", "display", "crash", "system", "notifications")


class Supervisor:
    def __init__(self, only=None):
        self.stop = threading.Event()
        self.loop = None
        self.threads = {}
        self.cleanup = []
        self.feed = None
        self.only = {name for name in (only or SERVICES) if name in SERVICES}

    def spawn(self, name, target):
        thread = threading.Thread(target=self._wrap, args=(name, target),
                                  name=name, daemon=True)
        thread.start()
        self.threads[name] = thread

    def _wrap(self, name, target):
        try:
            target(self.stop)
        except Exception as error:  # noqa: BLE001 - one service must not kill the rest
            log(f"{name}: stopped: {error}")

    def start_glib(self):
        import dbus  # noqa: F401 - imported here so --only=status stays light
        from dbus.mainloop.glib import DBusGMainLoop
        from gi.repository import GLib
        DBusGMainLoop(set_as_default=True)
        self.loop = GLib.MainLoop()
        for name in ("power", "audio"):
            if name not in self.only:
                continue
            try:
                from rice_services import audio_watch, power_policy
                module = power_policy if name == "power" else audio_watch
                cleanup = module.start(self.loop) if name == "power" else module.start()
                if cleanup:
                    self.cleanup.append(cleanup)
                log(f"{name}: started")
            except Exception as error:  # noqa: BLE001 - keep the other services alive
                log(f"{name}: failed to start: {error}")
        return GLib

    def start_threads(self):
        if "theme" in self.only:
            from rice_services import theme_watch
            self.spawn("theme", theme_watch.run)
        if "display" in self.only:
            from rice_services import display_autoload
            self.spawn("display", display_autoload.watch)
        if "crash" in self.only:
            from rice_services import crash_notify
            self.spawn("crash", crash_notify.run)
        if "system" in self.only:
            from rice_services import system_sampler
            self.spawn("system", system_sampler.run)
        if "notifications" in self.only:
            from rice_services import notification_feed
            self.feed = notification_feed.Feed()
            self.spawn("notifications", self.feed.run)

    def install_signals(self, GLib):
        def shutdown(*_args):
            log("stopping")
            self.stop.set()
            if self.loop:
                self.loop.quit()
            return False

        def clear_notifications(*_args):
            if self.feed:
                self.feed.request_clear()
            return True

        for number in (signal.SIGTERM, signal.SIGINT):
            GLib.unix_signal_add(GLib.PRIORITY_HIGH, number, shutdown)
        GLib.unix_signal_add(GLib.PRIORITY_HIGH, signal.SIGUSR1, clear_notifications)

    def run(self):
        pidfile = RUNTIME / "rice-watch.pid"
        pidfile.parent.mkdir(parents=True, exist_ok=True)
        lock = (RUNTIME / "rice-watch.lock").open("a")
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            print("rice-watch is already running", file=sys.stderr)
            return 1
        pidfile.write_text(str(os.getpid()) + "\n")
        log("starting: " + ", ".join(sorted(self.only)))
        try:
            GLib = self.start_glib()
            self.start_threads()
            self.install_signals(GLib)
            self.loop.run()
        finally:
            self.stop.set()
            for cleanup in reversed(self.cleanup):
                try:
                    cleanup()
                except Exception:  # noqa: BLE001 - best-effort shutdown
                    pass
            for name, thread in self.threads.items():
                thread.join(timeout=3)
                if thread.is_alive():
                    log(f"{name}: did not stop in time")
            try:
                if pidfile.read_text().strip() == str(os.getpid()):
                    pidfile.unlink(missing_ok=True)
            except OSError:
                pass
            log("stopped")
        return 0


def status():
    pidfile = RUNTIME / "rice-watch.pid"
    pid = None
    try:
        pid = int(pidfile.read_text().strip())
    except (OSError, ValueError):
        pass
    alive = False
    if pid:
        try:
            os.kill(pid, 0)
            alive = True
        except OSError:
            alive = False
    print(json.dumps({"pid": pid, "alive": alive, "services": list(SERVICES)}))
    return 0


def _prepare_path():
    binary = str(Path.home() / ".local/bin")
    current = os.environ.get("PATH", "/usr/local/bin:/usr/bin:/bin")
    if binary not in current.split(":"):
        os.environ["PATH"] = binary + ":" + current


def main(argv=None):
    _prepare_path()
    argv = list(sys.argv[1:] if argv is None else argv)
    if argv and argv[0] == "status":
        return status()
    only = None
    if argv and argv[0] == "--only":
        if len(argv) < 2:
            print("rice-watch: --only needs a comma-separated list", file=sys.stderr)
            return 2
        only = [item.strip() for item in argv[1].split(",") if item.strip()]
    threading.stack_size(2 * 1024 * 1024)
    return Supervisor(only).run()


if __name__ == "__main__":
    sys.exit(main())
