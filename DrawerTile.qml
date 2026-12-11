import QtQuick
import QtQuick.Controls as Controls
import "."

// Wide actionable tile used in the power drawer and settings shortcuts.
Controls.AbstractButton {
    id: root

    property string symbol: ""
    property string label: ""
    property string meta: ""
    property bool active: false
    property bool danger: false
    property real progress: -1

    implicitHeight: 58
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    opacity: enabled ? 1 : 0.45

    background: Rectangle {
        radius: Theme.smallRadius
        color: root.active ? Theme.accentFill(0.20) : root.danger && root.hovered ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16) : root.down ? Theme.controlActive : root.hovered ? Theme.controlHover : Theme.control
        border.width: 1
        border.color: root.active ? Theme.accentFill(0.42) : root.danger && root.hovered ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.38) : Theme.hairline
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(70)
            }
        }
    }

    Rectangle {
        visible: root.progress >= 0
        z: 3
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        height: 2
        width: parent.width * Math.max(0, Math.min(1, root.progress))
        radius: 1
        color: root.danger ? Theme.red : Theme.accent
    }

    contentItem: Row {
        spacing: 10
        Rectangle {
            width: 32
            height: 32
            radius: 9
            anchors.verticalCenter: parent.verticalCenter
            color: root.active ? Theme.accentFill(0.18) : root.danger ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.12) : Theme.ink(0.06)
            Icon {
                anchors.centerIn: parent
                name: root.symbol
                width: 16
                height: 16
                color: root.active ? Theme.accent : root.danger ? Theme.red : Theme.text
            }
        }
        Column {
            width: Math.max(0, parent.width - 46)
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                width: parent.width
                text: root.label
                elide: Text.ElideRight
                color: root.danger && root.hovered ? Theme.red : Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.typeBody
                font.weight: Font.Medium
            }
            Text {
                width: parent.width
                visible: root.meta.length > 0
                text: root.meta
                elide: Text.ElideRight
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeSmall
            }
        }
    }
}
