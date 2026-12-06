import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.AbstractButton {
    id: root
    property string subtext: ""
    property string trailing: ""
    property string symbol: ""
    property bool active: false
    property color textColor: Theme.text
    implicitHeight: subtext.length > 0 ? 58 : 40
    implicitWidth: 280
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: text + (subtext ? ", " + subtext : "")
    background: Rectangle {
        radius: Theme.smallRadius
        color: root.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20) : root.down ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24) : root.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent"
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.accent
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(65)
            }
        }
    }
    contentItem: Item {
        Icon {
            id: leading
            visible: root.symbol.length > 0
            name: root.symbol
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            color: root.active ? Theme.accent : Theme.subtext
        }
        Column {
            anchors.left: parent.left
            anchors.leftMargin: root.symbol ? 38 : 12
            anchors.right: tail.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text {
                width: parent.width
                text: root.text
                color: root.textColor
                font.family: Theme.font
                font.pixelSize: 13
                font.weight: root.active ? Font.Medium : Font.Normal
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: root.subtext.length > 0
                text: root.subtext
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
        Text {
            id: tail
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: root.trailing || (root.active ? "✓" : "")
            color: root.active ? Theme.accent : Theme.subtext
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
}
