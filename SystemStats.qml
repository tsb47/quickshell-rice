import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root
    property bool active: false
    property int interval: 3
    property var values: ({
            cpu: null,
            memory: null,
            memoryUsed: 0,
            memoryTotal: 0,
            disk: null,
            temperature: null
        })
    readonly property string helper: Quickshell.env("RICE_SYSTEM_HELPER") || Paths.helper("rice-system")
    onActiveChanged: {
        if (restart)
            restart.stop();
        if (sampler)
            sampler.running = active;
    }
    onIntervalChanged: if (sampler.running) {
        sampler.running = false;
        restart.restart();
    }
    property Timer restart: Timer {
        interval: 250
        onTriggered: sampler.running = root.active
    }
    property Process sampler: Process {
        running: root.active
        command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "--", "/usr/bin/python3", root.helper, "watch", String(root.interval)]
        stdout: SplitParser {
            onRead: data => {
                try {
                    root.values = JSON.parse(data);
                } catch (e) {}
            }
        }
    }
    Component.onDestruction: {
        restart.stop();
        sampler.running = false;
    }
}
