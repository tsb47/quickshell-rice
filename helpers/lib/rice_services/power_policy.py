#!/usr/bin/python3
"""Event-driven battery/AC policies with durable ownership of profile changes."""
import copy
import json
import math
import os
from pathlib import Path
import sys
sys.path.insert(0, os.environ.get("RICE_SETTINGS_LIB", str(Path.home() / ".local/share/rice")))
from rice_config import look as read_look

PROFILES = {'power-saver', 'balanced', 'performance'}


def initial(boot):
    return dict(version=1, boot=boot, episode=False, automatic=False,
                previous=None, observed=None, pending=None)


def load_state(path, boot, target='power-saver'):
    try:
        value = json.loads(path.read_text())
        assert value['version'] == 1 and value['boot'] == boot
        assert type(value['episode']) is bool and type(value['automatic']) is bool
        assert value['previous'] in PROFILES | {None} and value['observed'] in PROFILES | {None}
        assert not value['automatic'] or value['previous'] in PROFILES - {target}
        pending = value['pending']
        assert pending is None or (set(pending) == {'target', 'source', 'attempts'} and pending['target'] in PROFILES and pending['source'] in PROFILES and type(pending['attempts']) is int and 1 <= pending['attempts'] <= 3)
        return {key: value[key] for key in initial(boot)}
    except (OSError, ValueError, KeyError, TypeError, AssertionError):
        return initial(boot)


def atomic_save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (json.dumps(value, sort_keys=True, indent=2) + '\n').encode()
    temp = path.with_name(path.name + '.tmp')
    with temp.open('wb') as stream:
        os.chmod(temp, 0o600)
        stream.write(data)
        stream.flush()
        os.fsync(stream.fileno())
    if temp.read_bytes() != data:
        raise OSError('Power policy state read-back failed')
    os.replace(temp, path)
    fd = os.open(path.parent, os.O_DIRECTORY)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


def transition(state, *, enabled, ready, on_battery, percentage, profile, target='power-saver'):
    """Return durable next state and an optional profile request; no I/O."""
    if profile not in PROFILES:
        raise ValueError('Unknown power profile: ' + str(profile))
    s = copy.deepcopy(state)
    if target == 'performance':
        low = ready and not on_battery and percentage >= 75
        recovered = ready and (on_battery or percentage < 75)
    else:
        low = ready and on_battery and percentage <= 15
        recovered = ready and (not on_battery or percentage >= 20)
    pending = s['pending']
    if pending:
        if profile == pending['target']:
            s['pending'] = None
            if profile != target:
                s['automatic'] = False
        elif profile == pending['source']:
            valid = (enabled and low) if pending['target'] == target else (not enabled or recovered)
            if valid and pending['attempts'] < 3:
                pending['attempts'] += 1
                s['observed'] = profile
                return s, pending['target']
            if not ready and enabled:
                return s, None  # Wait for complete battery data before recovery.
            s['pending'] = None
            s['automatic'] = False
        else:
            s['pending'] = None
            s['automatic'] = False
    elif s['observed'] is not None and profile != s['observed']:
        s['automatic'] = False  # Manual change, including while service was stopped.
    s['observed'] = profile
    request = None
    if not enabled or recovered:
        if s['automatic'] and profile == target:
            request = s['previous']
        else:
            s['automatic'] = False
        s['episode'] = False
    elif low and not s['episode']:
        s['episode'] = True
        s['previous'] = profile
        if profile != target:
            s['automatic'] = True
            request = target
    if request:
        s['pending'] = dict(target=request, source=profile, attempts=1)
    return s, request


class Controller:
    def __init__(self, state, save, set_profile, target='power-saver'):
        self.state, self.save, self.set_profile = state, save, set_profile
        self.target = target

    def observe(self, profile):
        """Record every profile signal, even between debounced battery updates."""
        if profile not in PROFILES:
            return
        state = copy.deepcopy(self.state)
        pending = state['pending']
        if pending and profile == pending['target']:
            state['pending'] = None
            if profile != self.target:
                state['automatic'] = False
        elif profile != state['observed']:
            state['pending'] = None
            state['automatic'] = False
        state['observed'] = profile
        if state != self.state:
            self.save(state)
            self.state = state

    def update(self, **snapshot):
        next_state, request = transition(self.state, target=self.target, **snapshot)
        if next_state != self.state:
            # The previous profile and intent must survive even a crash inside Set.
            self.save(next_state)
            self.state = next_state
        if request:
            self.set_profile(request)
        return request


def update_policies(controller, performance, enabled, snapshot):
    # Restore the previous owner before handing control to the other policy.
    if controller.state['automatic'] or controller.state['pending']:
        request = controller.update(enabled=enabled, **snapshot)
        if not request:
            request = performance.update(enabled=True, **snapshot)
    else:
        request = performance.update(enabled=True, **snapshot)
        if not request:
            request = controller.update(enabled=enabled, **snapshot)
    return request


_lock = None


def start(loop):
    import fcntl
    import dbus
    os.environ.setdefault('GIO_USE_VFS', 'local')
    from gi.repository import Gio, GLib

    home = Path.home()
    look = Path(os.environ.get('XDG_CONFIG_HOME', home / '.config')) / 'rice/look.json'
    state_file = Path(os.environ.get('XDG_STATE_HOME', home / '.local/state')) / 'rice/power-policy.json'
    boot = Path('/proc/sys/kernel/random/boot_id').read_text().strip()
    global _lock
    try:
        _lock = (Path(os.environ['XDG_RUNTIME_DIR']) / 'rice-power-policy.lock').open('a')
        fcntl.flock(_lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        print('Power policy already running', flush=True)
        return None
    bus = dbus.SystemBus()
    props_iface = 'org.freedesktop.DBus.Properties'
    power_name = 'net.hadess.PowerProfiles'
    power_path = '/net/hadess/PowerProfiles'
    upower = 'org.freedesktop.UPower'
    device_path = '/org/freedesktop/UPower/devices/DisplayDevice'

    def props(name, path):
        return dbus.Interface(bus.get_object(name, path, introspect=False), props_iface)

    def set_profile(value):
        props(power_name, power_path).Set(power_name, 'ActiveProfile', dbus.String(value),
                                          signature='ssv', timeout=4)
        print('Requested power profile: ' + value, flush=True)

    controller = Controller(load_state(state_file, boot), lambda value: atomic_save(state_file, value), set_profile)
    performance_file = state_file.with_name('power-performance.json')
    performance = Controller(load_state(performance_file, boot, 'performance'),
                             lambda value: atomic_save(performance_file, value),
                             set_profile, 'performance')
    timer = 0
    last_error = None

    def schedule(delay=100):
        nonlocal timer
        if timer:
            GLib.source_remove(timer)
        timer = GLib.timeout_add(delay, evaluate)

    def evaluate():
        nonlocal timer, last_error
        timer = 0
        try:
            # A malformed/temporarily absent settings file is not an opt-out.
            settings = read_look()
            if not isinstance(settings, dict):
                raise ValueError('Invalid desktop settings')
            profile = str(props(power_name, power_path).Get(power_name, 'ActiveProfile', timeout=4))
            on_battery = bool(props(upower, '/org/freedesktop/UPower').Get(upower, 'OnBattery', timeout=4))
            battery = props(upower, device_path).GetAll(upower + '.Device', timeout=4)
            percentage = float(battery.get('Percentage', float('nan')))
            ready = bool(battery.get('IsPresent', False)) and math.isfinite(percentage) and 0 <= percentage <= 100
            snapshot = dict(ready=ready, on_battery=on_battery, percentage=percentage, profile=profile)
            request = update_policies(controller, performance,
                                      settings.get('power_auto_low_battery') is True, snapshot)
            if request:
                schedule(1000)  # Bounded confirmation/retry if a signal is missed.
            if last_error:
                print('Power policy recovered', flush=True)
            last_error = None
        except (OSError, ValueError, TypeError, dbus.DBusException) as error:
            message = str(error)
            if message != last_error:
                print('Power policy waiting: ' + message, file=sys.stderr, flush=True)
            last_error = message
            schedule(5000)  # Retry unavailable services; no timer while idle/healthy.
        return False

    def changed(interface, values, invalidated, path=None):
        if str(interface) == power_name and 'ActiveProfile' in values:
            try:
                controller.observe(str(values['ActiveProfile']))
                performance.observe(str(values['ActiveProfile']))
            except OSError as error:
                # Stop rather than risk issuing a request with stale ownership.
                print('Cannot persist power profile observation: ' + str(error), file=sys.stderr, flush=True)
                loop.quit()
                return
        if str(interface) in (power_name, upower, upower + '.Device'):
            schedule()

    bus.add_signal_receiver(changed, signal_name='PropertiesChanged', dbus_interface=props_iface,
                            bus_name=power_name, path=power_path, path_keyword='path')
    bus.add_signal_receiver(changed, signal_name='PropertiesChanged', dbus_interface=props_iface,
                            bus_name=upower, path='/org/freedesktop/UPower', path_keyword='path')
    bus.add_signal_receiver(changed, signal_name='PropertiesChanged', dbus_interface=props_iface,
                            bus_name=upower, path=device_path, path_keyword='path')

    def owner_changed(name, old, new):
        if str(name) in (power_name, upower):
            schedule()
    bus.add_signal_receiver(owner_changed, signal_name='NameOwnerChanged', dbus_interface='org.freedesktop.DBus')
    # Watch the directory so atomic replacement of look.json keeps working.
    monitor = Gio.File.new_for_path(str(look.parent)).monitor_directory(Gio.FileMonitorFlags.NONE, None)
    def settings_changed(monitor, file, other, event):
        if any(item and item.get_basename() == look.name for item in (file, other)):
            schedule()
    monitor.connect('changed', settings_changed)
    schedule(1)

    def cleanup():
        nonlocal timer
        if timer:
            GLib.source_remove(timer)
            timer = 0
        try:
            monitor.cancel()
        except Exception:
            pass
    return cleanup


def main():
    import dbus
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib
    DBusGMainLoop(set_as_default=True)
    loop = GLib.MainLoop()
    cleanup = start(loop)
    if cleanup is None:
        return 1
    try:
        loop.run()
    finally:
        cleanup()
    return 0


if __name__ == '__main__':
    main()
