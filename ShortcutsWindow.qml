import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "."

PanelWindow {
    id: root
    property var ui
    property var rows: []
    property string query: ""
    readonly property var filtered: rows.filter(r => (r.keys + " " + r.description + " " + r.category).toLowerCase().indexOf(query.toLowerCase()) >= 0)
    visible: ui.helpOpen
    screen: Quickshell.screens[0] || null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-shortcuts"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    Process {
        running: true
        command: ["/usr/bin/python3", Quickshell.env("RICE_KEYS_HELPER") || Paths.helper("rice-keys"), "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.rows = JSON.parse(text);
                } catch (e) {
                    root.rows = [];
                }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        MouseArea {
            anchors.fill: parent
            onClicked: root.ui.helpOpen = false
        }
    }
    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.ui.helpOpen = false
        Rectangle {
            width: Math.min(960, parent.width - 48)
            height: Math.min(720, parent.height - 64)
            anchors.centerIn: parent
            radius: Theme.windowRadius
            color: Theme.card
            border.width: 1
            border.color: Theme.hairlineStrong
            MouseArea {
                anchors.fill: parent
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16
                RowLayout {
                    Layout.fillWidth: true
                    DialogHeader {
                        Layout.fillWidth: true
                        symbol: "help"
                        title: "Keyboard shortcuts"
                        meta: "Super+K or Super+/"
                    }
                    ActionButton {
                        symbol: "close"
                        tooltip: "Close · Escape"
                        onClicked: root.ui.helpOpen = false
                    }
                }
                BodyText {
                    text: "Live desktop bindings and terminal controls"
                }
                Field {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: "Search keys, actions or categories…"
                    Accessible.name: "Search shortcuts"
                    onTextChanged: root.query = text
                    Component.onCompleted: forceActiveFocus()
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.filtered
                    spacing: 4
                    Controls.ScrollBar.vertical: Controls.ScrollBar {
                        active: true
                    }
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: 54
                        radius: 8
                        color: index % 2 ? Theme.surface : "transparent"
                        Text {
                            x: 12
                            width: parent.width * .44 - 20
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.keys
                            wrapMode: Text.WordWrap
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCompact
                            color: Theme.accent
                        }
                        Column {
                            x: parent.width * .44
                            width: parent.width * .56 - 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3
                            Text {
                                text: modelData.description
                                width: parent.width
                                elide: Text.ElideRight
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.typeBody
                            }
                            SectionLabel {
                                text: modelData.category
                                font.pixelSize: Theme.typeSmall
                            }
                        }
                    }
                }
            }
        }
    }
}
