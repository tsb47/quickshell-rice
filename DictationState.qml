pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string rawState: "offline"
    property int pid: 0
    property bool serviceOnline: true
    function refresh() {
        if (!probe.running)
            probe.running = true;
    }
    Component.onCompleted: refresh()
    Process {
        id: probe
        command: ["systemctl", "--user", "is-active", "--quiet", "voxtype.service"]
        onExited: (code, status) => root.serviceOnline = code === 0
    }
    property int elapsed: 0
    property string error: ""
    property string pendingAction: ""
    readonly property bool busy: dispatch.running || command.running
    onRecordingChanged: elapsed = 0
    Timer {
        interval: 1000
        repeat: true
        running: root.recording
        onTriggered: root.elapsed++
    }
    readonly property string state: serviceOnline && pid > 1 ? rawState : "offline"
    readonly property bool recording: state === "recording"
    readonly property bool processing: state === "transcribing" || state === "processing" || state === "loading"
    readonly property string label: busy ? "Sending command…" : recording ? "Recording…" : state === "loading" ? "Loading model…" : processing ? "Transcribing…" : state === "idle" ? "Ready" : "Offline"
    readonly property string helper: Quickshell.env("RICE_DICTATION_HELPER") || Paths.helper("rice-dictation")

    function toggle(ui) {
        if (busy || processing)
            return;
        pendingAction = recording ? "stop" : "start";
        error = "";
        if (ui) {
            if (ui.stageEditor)
                ui.stageEditor.requestClose();
            ui.close();
        }
        // This singleton survives closing the popup/Settings Loader. Let the
        // compositor return keyboard focus before recording or transcription.
        dispatch.start();
    }
    function cancel() {
        if (busy)
            return;
        error = "";
        run("cancel");
    }
    function run(action) {
        command.command = ["/usr/bin/python3", helper, action];
        command.running = true;
    }
    Timer {
        id: dispatch
        interval: 180
        onTriggered: root.run(root.pendingAction)
    }
    Process {
        id: command
        stderr: StdioCollector {
            id: commandError
        }
        onExited: (code, status) => {
            root.refresh();
            if (code !== 0)
                root.error = commandError.text.trim() || "The dictation command failed. Try again.";
        }
    }
    FileView {
        path: Paths.runtime + "/voxtype/state"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.rawState = text().trim().toLowerCase()
        onLoadFailed: root.rawState = "offline"
    }
    FileView {
        path: Paths.runtime + "/voxtype/pid"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.pid = parseInt(text().trim()) || 0;
            root.refresh();
        }
        onLoadFailed: root.pid = 0
    }
}
