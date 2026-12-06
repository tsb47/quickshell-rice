pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool enabled: false
    property bool ready: false
    property bool locked: false
    property bool outputsOn: true
    property var outputs: ({})
    // Stored state only: deriving this from `outputs` while the same handler
    // reset that map caused a binding loop (and reported active before the
    // first observer report).
    readonly property bool active: root.ready && !root.locked && root.outputsOn
    function screenActive(name) {
        return root.active && outputs[name] !== false;
    }
    function reset() {
        ready = false;
        locked = false;
        outputsOn = true;
        outputs = ({});
    }
    onEnabledChanged: {
        retry.stop();
        observer.running = enabled;
        if (!enabled)
            reset();
    }
    Process {
        id: observer
        running: root.enabled
        command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "--", Quickshell.env("HOME") + "/.local/share/rice/session-activity/rice-session-activity"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const value = JSON.parse(line);
                    if (typeof value.locked !== "boolean" || !value.outputs || typeof value.outputs !== "object")
                        return;
                    const names = Object.keys(value.outputs);
                    root.outputsOn = names.length === 0 || names.some(name => value.outputs[name] !== false);
                    root.outputs = value.outputs;
                    root.locked = value.locked;
                    root.ready = true;
                } catch (e) {}
            }
        }
        onExited: {
            root.reset();
            if (root.enabled)
                retry.restart();
        }
    }
    Timer {
        id: retry
        interval: 30000
        onTriggered: if (root.enabled)
            observer.running = true
    }
    Component.onDestruction: {
        retry.stop();
        observer.running = false;
    }
}
