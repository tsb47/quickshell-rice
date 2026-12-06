pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var connections: []
    property bool refreshQueued: false
    property bool active: false
    function start() {
        root.active = true;
        if (!status.running)
            status.running = true;
    }
    function refresh() {
        if (!root.active) {
            root.start();
            return;
        }
        if (status.running) {
            refreshQueued = true;
            return;
        }
        refreshQueued = false;
        status.running = true;
    }
    readonly property var vpnNames: connections.filter(c => c.active && (c.kind === "vpn" || c.kind === "wireguard")).map(c => c.name)
    Process {
        id: status
        running: root.active && Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        command: ["python3", Paths.helper("rice-network"), "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const rows = JSON.parse(text);
                    root.connections = Array.isArray(rows) ? rows : [];
                } catch (e) {
                    root.connections = [];
                }
            }
        }
        onExited: if (root.refreshQueued)
            settle.restart()
    }
    Timer {
        id: settle
        interval: 400
        onTriggered: root.refresh()
    }
    Process {
        id: watcher
        running: root.active && Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "--", "nmcli", "monitor"]
        stdout: SplitParser {
            onRead: line => settle.restart()
        }
        onExited: if (root.active)
            retry.restart()
    }
    Component.onDestruction: {
        retry.stop();
        watcher.running = false;
    }
    Timer {
        id: retry
        interval: 15000
        onTriggered: if (root.active && Quickshell.env("RICE_STAGE_PREVIEW") !== "1")
            watcher.running = true
    }
}
