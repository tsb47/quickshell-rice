pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool enabled: false
    property bool ready: false
    property bool locked: false
    property var outputs: ({})
    readonly property bool active: !locked && (Object.keys(outputs).length === 0 || Object.keys(outputs).some(name => outputs[name] !== false))
    function screenActive(name) { return active && outputs[name] !== false; }
    function reset() { ready = false; locked = false; outputs = ({}); }
    onEnabledChanged: {
        retry.stop();
        observer.running = enabled;
        if (!enabled) reset();
    }
    Process {
        id: observer
        running: root.enabled
        command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "--",
            Quickshell.env("HOME") + "/.local/share/rice/session-activity/rice-session-activity"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const value = JSON.parse(line);
                    if (typeof value.locked !== "boolean" || !value.outputs || typeof value.outputs !== "object") return;
                    root.outputs = value.outputs; root.locked = value.locked; root.ready = true;
                } catch (e) {}
            }
        }
        onExited: { root.reset(); if (root.enabled) retry.restart(); }
    }
    Timer { id: retry; interval: 30000; onTriggered: if (root.enabled) observer.running = true; }
    Component.onDestruction: { retry.stop(); observer.running = false; }
}
