import QtQuick
import Quickshell
import Quickshell.Io
import "."

Column {
    id: root
    property real brightness: 50
    property bool available: false
    property bool pendingWrite: false
    property string error: ""
    property bool showTitle: true
    property bool showHint: true
    property bool active: true
    readonly property string helper: Quickshell.env("RICE_BRIGHTNESS_HELPER") || "brightnessctl"
    width: parent.width
    spacing: 12
    function refresh() {
        if (!reader.running && !writer.running && !pendingWrite)
            reader.running = true;
    }
    function flush() {
        if (writer.running || !pendingWrite)
            return;
        pendingWrite = false;
        writer.command = [helper, "set", Math.round(brightness) + "%"];
        writer.running = true;
    }
    Component.onCompleted: if (root.active)
        refresh()
    onActiveChanged: if (root.active)
        refresh()
    Text {
        visible: root.showTitle
        text: "Laptop brightness"
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.typeSection
        font.weight: Font.DemiBold
    }
    Process {
        id: reader
        command: [root.helper, "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split(","), value = fields.length >= 4 ? parseFloat(fields[3]) : NaN;
                root.available = Number.isFinite(value);
                if (root.available && !root.pendingWrite && !writer.running)
                    root.brightness = value;
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.available = false;
        }
    }
    SettingSlider {
        width: parent.width
        label: "Brightness"
        value: root.brightness
        from: 5
        to: 100
        unit: "%"
        enabled: root.available
        onChanged: value => {
            root.brightness = value;
            root.error = "";
            root.pendingWrite = true;
            debounce.restart();
        }
    }
    Timer {
        id: debounce
        interval: 180
        onTriggered: root.flush()
    }
    Timer {
        interval: 2000
        repeat: true
        running: root.visible && root.active && Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        onTriggered: root.refresh()
    }
    Process {
        id: writer
        stderr: StdioCollector {
            id: failure
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.error = failure.text.trim() || "Could not change brightness. Check backlight permissions.";
            if (root.pendingWrite)
                debounce.restart();
            else
                root.refresh();
        }
    }
    SectionLabel {
        visible: root.showHint || root.error.length > 0
        width: parent.width
        wrapMode: Text.WordWrap
        color: root.error ? Theme.red : Theme.subtext
        text: root.error || (root.available ? "Hardware-key changes are reflected while this page is open. External-monitor brightness may require the monitor's own controls." : "No controllable display backlight was found.")
    }
}
