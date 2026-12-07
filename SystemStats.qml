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
    // The supervisor samples only while a shell is connected, so the sampler
    // costs nothing when no system widget or page needs it.
    property bool attach: false
    property int failures: 0
    function request() {
        if (sampler.connected)
            sampler.write(JSON.stringify({
                interval: root.interval
            }) + "\n");
    }
    onActiveChanged: {
        if (root.active) {
            root.attach = true;
            root.request();
        } else {
            retry.stop();
            root.attach = false;
        }
    }
    onIntervalChanged: root.request()
    property Socket sampler: Socket {
        id: sampler
        path: Paths.runtime + "/rice/system.sock"
        connected: root.active && root.attach
        parser: SplitParser {
            onRead: data => {
                try {
                    root.values = JSON.parse(data);
                } catch (e) {}
            }
        }
        onConnectionStateChanged: {
            if (connected) {
                root.failures = 0;
                retry.stop();
                root.request();
            } else if (root.active) {
                root.failures++;
                retry.restart();
            }
        }
    }
    property Timer retry: Timer {
        id: retry
        interval: Math.min(30000, 1000 * Math.pow(2, Math.min(5, root.failures)))
        onTriggered: {
            root.attach = false;
            Qt.callLater(() => {
                root.attach = root.active;
            });
        }
    }
    Component.onCompleted: root.attach = root.active
    Component.onDestruction: {
        retry.stop();
        root.attach = false;
    }
}
