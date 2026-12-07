#!/usr/bin/python3
"""Bluetooth output policy driven by BlueZ connections and Pulse sink identities."""
import json
import os
from pathlib import Path
import subprocess
import sys
import time
sys.path.insert(0, os.environ.get("RICE_SETTINGS_LIB", str(Path.home() / ".local/share/rice")))
from rice_config import look as read_look

HOME=Path.home()
LOOK=Path(os.environ.get('XDG_CONFIG_HOME',HOME/'.config'))/'rice/look.json'
STATUS=Path(os.environ.get('XDG_STATE_HOME',HOME/'.local/state'))/'rice/audio-routing.json'

def pactl(*args):
    result=subprocess.run(['pactl',*args],capture_output=True,text=True,timeout=6,env={**os.environ,'LC_ALL':'C'})
    if result.returncode:raise RuntimeError(result.stderr.strip() or result.stdout.strip())
    return result.stdout.strip()

def address(sink):
    props=sink.get('properties',{})
    value=props.get('api.bluez5.address') or props.get('device.string','')
    if props.get('device.api')=='bluez5' or sink.get('name','').startswith('bluez_output'):
        if not value:value=sink['name'].split('.',1)[-1][:17]
        return value.replace('_',':').upper()
    return ''

def identity(sink):
    return (sink['name'],sink['index'],str(sink.get('properties',{}).get('object.serial','')))

def speakers(sink):
    props=sink.get('properties',{})
    return 'speaker' in sink.get('active_port','').lower() or (props.get('device.form_factor')=='internal' and 'hdmi' not in sink.get('name',''))

class RoutingPolicy:
    def __init__(self,command=pactl):
        self.command=command;self.known=set();self.connected=set();self.initial=True
        self.enabled=False;self.pending=None;self.deadline=0;self.previous='';self.selected='';self.streams=set()
    def reconcile(self,connected,sinks,streams,default,enabled,now):
        current=set(connected);available=[s for s in sinks if address(s) in current]
        stream_ids={s['index'] for s in streams};new_streams=stream_ids-self.streams
        identities={identity(s) for s in available}
        new_connections=current-self.connected
        added=[s for s in available if identity(s) not in self.known]
        activation=enabled and (not self.enabled or self.initial)
        self.known=identities;self.connected=current;self.initial=False;self.enabled=enabled
        if not enabled:self.pending=None;self.streams=stream_ids;return {'state':'disabled','message':'Automatic headphone routing is off'}
        if activation or new_connections or added:
            candidates=[s for s in added if address(s) in new_connections] or added
            chosen=next((s for s in available if s['name']==default),None) if activation else None
            if chosen:self.pending=address(chosen)
            elif candidates:self.pending=address(max(candidates,key=lambda s:s['index']))
            elif new_connections:self.pending=sorted(new_connections)[-1]
            elif available:self.pending=address(max(available,key=lambda s:s['index']))
            if self.pending:self.deadline=now+20
        if self.pending and self.pending not in current:self.pending=None
        if self.pending:
            matches=[s for s in available if address(s)==self.pending]
            if not matches:
                if now>self.deadline:self.pending=None;return {'state':'waiting','message':'Headphones connected; no audio output is available yet'}
                return {'state':'waiting','message':'Waiting for the connected headphones to expose an audio output'}
            target=max(matches,key=lambda s:s['index'])
            old=next((s for s in sinks if s['name']==default),None)
            if old and not address(old):self.previous=old['name']
            if default!=target['name']:self.command('set-default-sink',target['name'])
            # WirePlumber may restore a stream's old speaker route even after the
            # default changes. Migrate speakers/old-default, preserving other routes.
            follow={s['index'] for s in sinks if s['name']==default or s['name']==self.selected or speakers(s)}
            moved=0
            for stream in streams:
                if stream['sink']!=target['index'] and stream['sink'] in follow:
                    self.command('move-sink-input',str(stream['index']),target['name']);moved+=1
            self.selected=target['name'];self.pending=None;self.streams=stream_ids
            return {'state':'routed','message':'Using '+target.get('description',target['name']),'output':target['name'],'movedStreams':moved}
        if self.selected and default==self.selected:
            target=next((s for s in sinks if s['name']==self.selected),None)
            speaker_ids={s['index'] for s in sinks if speakers(s)}
            if target:
                for stream in streams:
                    if stream['index'] in new_streams and stream['sink'] in speaker_ids:self.command('move-sink-input',str(stream['index']),self.selected)
        if self.selected and not any(s['name']==self.selected for s in sinks):
            if default==self.selected or not any(s['name']==default for s in sinks):
                fallback=next((s for s in sinks if s['name']==self.previous),None) or next((s for s in sinks if not address(s)),None)
                if fallback:self.command('set-default-sink',fallback['name'])
            self.selected=''
        self.streams=stream_ids
        return None

def start():
    import dbus
    from gi.repository import GLib, Gio
    bus=dbus.SystemBus();policy=RoutingPolicy();last=None;pending_timer=0;last_tick=0
    def publish(value):
        nonlocal last
        if value==last:return
        last=value;STATUS.parent.mkdir(parents=True,exist_ok=True)
        temp=STATUS.with_suffix('.tmp');temp.write_text(json.dumps({**value,'updated':time.time()},indent=2)+'\n');temp.replace(STATUS)
        print(json.dumps(value),flush=True)
    def connected_devices(exposed):
        manager=dbus.Interface(bus.get_object('org.bluez','/'),'org.freedesktop.DBus.ObjectManager')
        result=[]
        for interfaces in manager.GetManagedObjects().values():
            device=interfaces.get('org.bluez.Device1',{})
            mac=str(device.get('Address','')).upper()
            audio=(int(device.get('Class',0))&0x1f00)==0x0400 or any(str(u).lower().startswith(('0000110b','00001108','0000111e','0000184e','00001850')) for u in device.get('UUIDs',[]))
            if device.get('Connected') and (audio or mac in exposed):result.append(mac)
        return result
    def tick():
        nonlocal pending_timer,last_tick
        pending_timer=0;last_tick=time.monotonic()
        try:
            prefs=read_look()
            enabled=prefs.get('audio_auto_headphones',True)
            if not enabled:
                publish(policy.reconcile([],[],[],'',False,time.monotonic()));return False
            sinks=json.loads(pactl('--format=json','list','sinks'))
            streams=json.loads(pactl('--format=json','list','sink-inputs'))
            default=pactl('get-default-sink')
            result=policy.reconcile(connected_devices({address(s) for s in sinks}),sinks,streams,default,enabled,time.monotonic())
            if result:publish(result)
            elif last is None or last.get('state')=='error' or (last.get('state')=='waiting' and not policy.connected):publish({'state':'ready','message':'Watching for Bluetooth audio connections'})
        except Exception as error:
            publish({'state':'error','message':str(error)});GLib.timeout_add_seconds(2,schedule)
        return False
    def schedule(*args):
        nonlocal pending_timer
        if not pending_timer:pending_timer=GLib.timeout_add(250,tick)
    def properties(interface,changes,invalidated,path=None):
        if str(interface)=='org.bluez.Device1' and any(key in changes for key in ('Connected','ServicesResolved')):
            if 'Connected' in changes and path:
                policy.connected.discard(str(path).split('dev_')[-1].replace('_',':').upper())
            schedule()
    bus.add_signal_receiver(properties,dbus_interface='org.freedesktop.DBus.Properties',signal_name='PropertiesChanged',path_keyword='path')
    bus.add_signal_receiver(schedule,dbus_interface='org.freedesktop.DBus.ObjectManager',signal_name='InterfacesAdded')
    watcher=Gio.File.new_for_path(str(LOOK.parent)).monitor_directory(Gio.FileMonitorFlags.NONE,None)
    def preference_changed(monitor,file,other,event):
        if file.get_basename()!='look.json':return
        try:
            if read_look().get('audio_auto_headphones',True)!=policy.enabled:schedule()
        except (OSError,ValueError):pass
    watcher.connect('changed',preference_changed)
    child=None
    def subscribe():
        nonlocal child
        child=subprocess.Popen(['pactl','subscribe'],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,env={**os.environ,'LC_ALL':'C'})
        os.set_blocking(child.stdout.fileno(),False)
        def event(fd,condition):
            if condition&(GLib.IO_HUP|GLib.IO_ERR):
                child.wait();GLib.timeout_add_seconds(3,subscribe);return False
            try:data=os.read(fd,65536)
            except BlockingIOError:return True
            if policy.pending or (any(word in data for word in (b'sink',b'card',b'server')) and (b"'new'" in data or b"'remove'" in data)):schedule()
            return True
        GLib.io_add_watch(child.stdout.fileno(),GLib.IO_IN|GLib.IO_HUP|GLib.IO_ERR,event)
        schedule();return False
    def reconcile_fallback():
        if policy.pending or time.monotonic()-last_tick>=30:schedule()
        return True
    subscribe();GLib.timeout_add_seconds(5,reconcile_fallback)

    def cleanup():
        try:
            watcher.cancel()
        except Exception:
            pass
        if child and child.poll() is None:
            child.terminate()
            try:child.wait(timeout=3)
            except subprocess.TimeoutExpired:child.kill()
    return cleanup


def main():
    import dbus
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib
    DBusGMainLoop(set_as_default=True)
    loop = GLib.MainLoop()
    cleanup = start()
    try:
        loop.run()
    finally:
        cleanup()
    return 0
