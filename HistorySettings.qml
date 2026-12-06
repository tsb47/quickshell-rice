import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import "."

Flickable {
    id: root
    property var editor
    property var history: []
    property var presets: []
    property string message: ""
    property var proposal: null
    clip: true
    contentHeight: body.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }
    function refresh() {
        historyProcess.running = true;
        presetsProcess.running = true;
    }
    function run(action, value) {
        if (operation.running)
            return;
        operation.command = ["python3", editor.helper, action, value];
        operation.running = true;
    }
    Component.onCompleted: refresh()
    Process {
        id: historyProcess
        command: ["python3", root.editor.helper, "history"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.history = JSON.parse(text).reverse();
                } catch (e) {}
            }
        }
    }
    Process {
        id: presetsProcess
        command: ["python3", root.editor.helper, "presets"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.presets = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: operation
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.message = r.message || "Done";
                    root.proposal = r.values ? r : null;
                } catch (e) {
                    root.message = "Could not complete the operation";
                }
            }
        }
        onExited: root.refresh()
    }
    Column {
        id: body
        width: Math.min(parent.width - 14, 680)
        spacing: 16
        PageTitle {
            text: "Presets & history"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Save a coordinated desktop. Presets include wallpaper, windows, bar and motion, but preserve lock and audio policies."
        }
        SectionHeader {
            text: "Your presets"
        }
        Row {
            spacing: 8
            Field {
                id: name
                placeholderText: "Preset name"
                Accessible.name: "Preset name"
                width: 220
            }
            ActionButton {
                text: "Save current"
                primary: true
                enabled: name.text.length > 0 && !root.editor.settings.busy
                onClicked: root.run("save-preset", name.text)
            }
        }
        Flow {
            width: parent.width
            spacing: 10
            Repeater {
                model: root.presets
                Rectangle {
                    required property string modelData
                    width: 168
                    height: 66
                    radius: Theme.smallRadius
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                    border.width: 1
                    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
                    Column {
                        width: parent.width - 24
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7
                        Text {
                            text: modelData
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                            width: parent.width
                        }
                        Row {
                            spacing: 3
                            Repeater {
                                model: ["accent", "tertiary", "surface"]
                                Rectangle {
                                    required property string modelData
                                    width: 24
                                    height: 6
                                    radius: 3
                                    color: Theme[modelData]
                                }
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.run("inspect-preset", modelData)
                    }
                }
            }
        }
        BodyText {
            visible: root.presets.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: "No presets yet. Save the current desktop to create one."
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        }
        SectionHeader {
            text: "Import and export"
        }
        Field {
            id: path
            width: parent.width
            placeholderText: Paths.home + "/Documents/desktop-preset.json"
            Accessible.name: "Preset file path"
        }
        Row {
            spacing: 8
            ActionButton {
                text: "Preview import"
                enabled: path.text.length > 0
                onClicked: root.run("inspect-file", path.text)
            }
            ActionButton {
                text: "Export current"
                enabled: path.text.length > 0 && !root.editor.settings.busy
                onClicked: root.run("export-preset", path.text)
            }
        }
        BodyText {
            visible: root.message.length > 0
            text: root.message
            width: parent.width
            wrapMode: Text.WordWrap
        }
        Column {
            visible: !!root.proposal
            width: parent.width
            spacing: 8
            Repeater {
                model: root.proposal ? root.proposal.changes : []
                BodyText {
                    required property var modelData
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: modelData.key.replace(/_/g, " ") + ": " + JSON.stringify(modelData.before).slice(0, 100) + " → " + JSON.stringify(modelData.after).slice(0, 100)
                }
            }
            ActionButton {
                text: "Apply preset"
                primary: true
                onClicked: {
                    root.editor.settings.patch(root.proposal.values);
                    root.proposal = null;
                    root.message = "Preset applied · Undo restores the previous settings";
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        }
        Row {
            spacing: 10
            SectionHeader {
                text: "Recent changes"
            }
            ActionButton {
                text: "Refresh"
                onClicked: root.refresh()
            }
        }
        BodyText {
            visible: root.history.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Change history appears here after you edit settings."
        }
        Repeater {
            model: root.history
            MenuRow {
                required property var modelData
                width: parent.width
                text: modelData.keys.map(k => k.replace(/_/g, " ")).join(", ")
                subtext: new Date(modelData.time * 1000).toLocaleString() + " · Click to restore previous values"
                onClicked: root.editor.settings.patch(modelData.before)
            }
        }
    }
}
