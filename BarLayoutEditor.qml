import QtQuick
import QtQuick.Controls as Controls
import "Schema.js" as Schema
import "."

Item {
    id: root
    property var layout
    property string selected
    signal picked(string id)
    signal moved(string id, string zone, int index)
    signal removed(string id)
    property string dragging: ""
    property int dropZone: -1
    property int dropIndex: 0
    implicitHeight: 180
    Row {
        anchors.fill: parent
        spacing: 8
        Repeater {
            id: zones
            model: ["left", "center", "right"]
            Rectangle {
                id: zone
                required property string modelData
                required property int index
                width: (root.width - 16) / 3
                height: root.height
                radius: 8
                color: Theme.bg
                border.color: root.dropZone === index ? Theme.accent : Theme.border
                border.width: 1
                SectionLabel {
                    x: 8
                    y: 7
                    text: zone.modelData.toUpperCase()
                }
                readonly property real scroll: viewport.contentY
                Flickable {
                    id: viewport
                    x: 6
                    y: 32
                    width: parent.width - 12
                    height: parent.height - 38
                    contentHeight: chips.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: Controls.ScrollBar {
                        active: true
                    }
                    Column {
                        id: chips
                        width: parent.width
                        spacing: 5
                        Repeater {
                            model: root.layout[zone.modelData]
                            Controls.AbstractButton {
                                id: chip
                                required property string modelData
                                width: chips.width
                                height: 30
                                focusPolicy: Qt.StrongFocus
                                Accessible.name: Schema.names[modelData]
                                onClicked: root.picked(modelData)
                                Keys.onDeletePressed: root.removed(modelData)
                                background: Rectangle {
                                    radius: 5
                                    color: root.selected === chip.modelData ? Theme.selected : Theme.surface
                                    border.width: chip.activeFocus ? 1 : 0
                                    border.color: Theme.accent
                                }
                                contentItem: Text {
                                    text: Schema.names[chip.modelData]
                                    color: Theme.text
                                    font.family: Theme.font
                                    font.pixelSize: Theme.typeCompact
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                    leftPadding: 8
                                    rightPadding: 32
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.OpenHandCursor
                                    preventStealing: true
                                    property point origin
                                    onPressed: event => {
                                        origin = chip.mapToItem(root, event.x, event.y);
                                        root.picked(chip.modelData);
                                    }
                                    onPositionChanged: event => {
                                        if (!pressed)
                                            return;
                                        const p = chip.mapToItem(root, event.x, event.y);
                                        if (Math.abs(p.x - origin.x) + Math.abs(p.y - origin.y) > 8)
                                            root.dragging = chip.modelData;
                                        if (root.dragging) {
                                            ghost.x = p.x - 50;
                                            ghost.y = p.y - 15;
                                            root.dropZone = p.x < 0 || p.x > root.width ? -1 : Math.min(2, Math.floor(p.x / ((root.width + 8) / 3)));
                                            if (root.dropZone >= 0)
                                                root.dropIndex = Math.max(0, Math.min(root.layout[["left", "center", "right"][root.dropZone]].length, Math.floor((p.y - 32 + zones.itemAt(root.dropZone).scroll) / 35)));
                                        }
                                    }
                                    onReleased: {
                                        if (root.dragging && root.dropZone >= 0)
                                            root.moved(root.dragging, ["left", "center", "right"][root.dropZone], root.dropIndex);
                                        root.dragging = "";
                                        root.dropZone = -1;
                                    }
                                    onCanceled: {
                                        root.dragging = "";
                                        root.dropZone = -1;
                                    }
                                }
                                ActionButton {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28
                                    height: 28
                                    symbol: "close"
                                    tooltip: "Remove " + Schema.names[chip.modelData]
                                    onClicked: root.removed(chip.modelData)
                                }
                            }
                        }
                    }
                    Rectangle {
                        visible: root.dragging.length > 0 && root.dropZone === zone.index
                        x: 0
                        y: root.dropIndex * 35 - 2
                        width: parent.width
                        height: 2
                        color: Theme.accent
                    }
                }
            }
        }
    }
    Rectangle {
        id: ghost
        visible: root.dragging.length > 0
        z: 20
        width: 130
        height: 30
        radius: 6
        color: Theme.accent
        Text {
            anchors.centerIn: parent
            text: Schema.names[root.dragging] || ""
            color: Theme.bg
            font.family: Theme.font
            font.pixelSize: Theme.typeCompact
        }
    }
}
