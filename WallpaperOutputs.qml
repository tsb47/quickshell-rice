import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Item {
    id: root
    property int attempts: 0
    property bool queued: false
    function schedule() {
        if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
            return;
        attempts = 0;
        queued = true;
        settle.interval = 700;
        settle.restart();
    }
    Component.onCompleted: schedule()
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitoraddedv2", "monitorremoved"].indexOf(event.name) >= 0)
                root.schedule();
        }
    }
    Timer {
        id: settle
        onTriggered: {
            if (worker.running) {
                root.queued = true;
                return;
            }
            root.queued = false;
            worker.running = true;
        }
    }
    Process {
        id: worker
        command: ["python3", Quickshell.env("RICE_WALLPAPER_SYNC_HELPER") || Paths.helper("rice-wallpaper-sync")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (value.retry && (value.delay === 10000 || root.attempts++ < 5)) {
                        root.queued = true;
                        settle.interval = value.delay || 1500;
                    } else if (!value.ok || value.retry)
                        console.warn("Wallpaper outputs: " + (value.message || "New display did not become ready"));
                } catch (error) {
                    console.warn("Could not read wallpaper output status");
                }
            }
        }
        onExited: if (root.queued)
            settle.restart()
    }
}
