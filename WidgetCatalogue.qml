pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var entries: []
    property string error: ""
    readonly property bool loading: scan.running
    function find(id) {
        return entries.find(e => e.id === id) || null;
    }
    function refresh() {
        if (!scan.running && entries.length === 0)
            scan.running = true;
    }
    Process {
        id: scan
        running: false
        command: ["/usr/bin/python3", Quickshell.env("HOME") + "/.local/lib/rice_widgets.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.entries = JSON.parse(text);
                    root.error = "";
                } catch (e) {
                    root.error = "Could not read the installed Ryoku widget catalogue.";
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.error = "Widget catalogue scan failed.";
        }
    }
}
