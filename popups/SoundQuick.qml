import QtQuick
import QtQuick.Controls as Controls
import Quickshell.Services.Pipewire
import ".."

Card {
    id: root
    property var sink
    property var source
    property var ui
    property bool outputsOpen: true
    property bool microphoneOpen: true
    property bool appsOpen: true
    readonly property var outputs: Pipewire.nodes.values.filter(n => !n.isStream && n.isSink && n.audio)
    readonly property var inputs: Pipewire.nodes.values.filter(n => !n.isStream && !n.isSink && n.audio)
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.audio && !/^(bluez_|loopback-)/.test(n.name) && !String((n.properties || {})["media.class"] || "").endsWith("/Internal"))
    PwObjectTracker {
        objects: [root.sink, root.source].filter(Boolean).concat(root.outputs, root.inputs, root.appsOpen ? root.streams : [])
    }
    function name(node) {
        return node ? node.description || node.name : "Unavailable";
    }
    implicitHeight: body.implicitHeight + pad * 2
    Flickable {
        anchors.fill: parent
        anchors.margins: root.pad
        clip: true
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        Column {
            id: body
            width: parent.width
            spacing: 8
            DialogHeader {
                width: parent.width
                symbol: "audio"
                title: "Sound"
                meta: root.name(root.sink)
            }
            SectionHeader {
                text: "Output"
            }
            VolumeRow {
                width: parent.width
                node: root.sink
                label: "Output volume"
            }
            MenuRow {
                width: parent.width
                text: "Output device"
                trailing: root.outputsOpen ? "⌃" : "⌄"
                onClicked: root.outputsOpen = !root.outputsOpen
            }
            Column {
                visible: root.outputsOpen
                width: parent.width
                Repeater {
                    model: root.outputs
                    MenuRow {
                        required property var modelData
                        width: parent.width
                        text: root.name(modelData)
                        active: modelData === root.sink
                        onClicked: {
                            Pipewire.preferredDefaultAudioSink = modelData;
                            root.outputsOpen = false;
                        }
                    }
                }
            }
            SectionHeader {
                text: "Input"
            }
            VolumeRow {
                width: parent.width
                node: root.source
                symbol: "mic"
                label: "Microphone level"
            }
            MenuRow {
                width: parent.width
                text: "Input device"
                subtext: root.name(root.source)
                trailing: root.microphoneOpen ? "⌃" : "⌄"
                onClicked: root.microphoneOpen = !root.microphoneOpen
            }
            Column {
                visible: root.microphoneOpen
                width: parent.width
                Repeater {
                    model: root.inputs
                    MenuRow {
                        required property var modelData
                        width: parent.width
                        text: root.name(modelData)
                        active: modelData === root.source
                        onClicked: {
                            Pipewire.preferredDefaultAudioSource = modelData;
                            root.microphoneOpen = false;
                        }
                    }
                }
            }
            Divider {
                visible: root.streams.length > 0
            }
            SectionHeader {
                visible: root.streams.length > 0
                text: "Applications"
            }
            MenuRow {
                visible: root.streams.length > 0
                width: parent.width
                text: root.appsOpen ? "Hide application mixer" : "Show application mixer"
                trailing: root.appsOpen ? "⌃" : "⌄"
                onClicked: root.appsOpen = !root.appsOpen
            }
            Column {
                visible: root.appsOpen
                width: parent.width
                spacing: 10
                Repeater {
                    model: root.appsOpen ? root.streams : []
                    Column {
                        required property var modelData
                        width: parent.width
                        SectionLabel {
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.name(parent.modelData)
                        }
                        VolumeRow {
                            width: parent.width
                            node: parent.modelData
                            label: "Application volume"
                        }
                    }
                }
            }
            ActionButton {
                text: "Sound settings…"
                symbol: "settings"
                onClicked: root.ui.settingsTo("sound")
            }
        }
    }
}
