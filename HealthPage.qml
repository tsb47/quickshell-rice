import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import "."

Flickable {
    id: root
    property var report: ({
            services: []
        })
    property string message: ""
    property string confirmRestart: ""
    readonly property string helper: Quickshell.env("RICE_HEALTH_HELPER") || Paths.helper("rice-health")
    clip: true
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {}
    function refresh() {
        if (!query.running)
            query.running = true;
    }
    Component.onCompleted: refresh()
    Process {
        id: query
        command: ["python3", root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (!value.ok)
                        throw new Error(value.message);
                    root.report = value;
                    root.message = "";
                } catch (error) {
                    root.message = String(error);
                }
            }
        }
    }
    Process {
        id: repair
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.message = JSON.parse(text).message || "";
                } catch (error) {
                    root.message = "Service action failed";
                }
            }
        }
        onExited: root.refresh()
    }
    Column {
        id: body
        width: parent.width - 14
        spacing: 14
        Text {
            text: "Desktop health"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeTitle
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "On-demand service checks. Memory figures are service cgroup usage; they are not a CPU benchmark."
        }
        ActionButton {
            text: query.running ? "Checking…" : "Refresh health"
            enabled: !query.running && !repair.running
            onClicked: root.refresh()
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.report.power || "Reading automation state…"
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.report.compositorErrors ? "Hyprland: " + root.report.compositorErrors : root.report.ok ? "Hyprland configuration: no errors" : ""
            color: root.report.compositorErrors ? Theme.red : Theme.subtext
        }
        Repeater {
            model: root.report.services || []
            Column {
                required property var modelData
                width: parent.width
                spacing: 6
                Text {
                    text: parent.modelData.id
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLabel
                    color: Theme.text
                }
                SectionLabel {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: parent.modelData.state + " · " + parent.modelData.restarts + " failure restarts" + (parent.modelData.memory === null ? "" : " · " + parent.modelData.memory + " MiB")
                    color: parent.modelData.state === "active" ? Theme.subtext : Theme.red
                }
                ActionButton {
                    visible: parent.modelData.restartable
                    text: root.confirmRestart === parent.modelData.id ? "Confirm restart" : "Restart service…"
                    enabled: !repair.running
                    onClicked: {
                        const name = parent.modelData.id;
                        if (root.confirmRestart !== name)
                            root.confirmRestart = name;
                        else {
                            root.confirmRestart = "";
                            repair.command = ["python3", root.helper, "restart", name];
                            repair.running = true;
                        }
                    }
                }
            }
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.message
            color: Theme.red
        }
    }
}
