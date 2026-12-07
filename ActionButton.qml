import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.AbstractButton {
    id: root
    property bool primary: false
    property bool danger: false
    property string symbol: ""
    property string tooltip: ""

    readonly property color hoverFill: Theme.controlHover
    readonly property color pressFill: Theme.controlActive
    readonly property color restFill: Theme.control
    readonly property color hairline: Theme.hairline

    implicitWidth: content.implicitWidth + (text ? 20 : 16)
    implicitHeight: Theme.controlHeight
    padding: 8
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    palette.toolTipBase: Theme.surface
    palette.toolTipText: Theme.text
    Accessible.name: text || tooltip
    Hint {
        visible: root.hovered && root.tooltip.length > 0
        text: root.tooltip
    }
    opacity: enabled ? 1 : 0.45

    background: Rectangle {
        radius: Theme.smallRadius
        color: root.down ? root.pressFill : root.primary ? (root.danger ? Theme.red : Theme.accent) : root.hovered ? root.hoverFill : root.restFill
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.accent
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(65)
            }
        }
    }

    contentItem: Row {
        id: content
        spacing: root.symbol && root.text ? 7 : 0
        Icon {
            visible: root.symbol.length > 0
            name: root.symbol
            anchors.verticalCenter: parent.verticalCenter
            color: root.primary ? Theme.bg : root.danger ? Theme.red : Theme.text
        }
        Text {
            id: label
            visible: root.text.length > 0
            text: root.text
            anchors.verticalCenter: parent.verticalCenter
            color: root.primary ? Theme.bg : root.danger ? Theme.red : Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeCompact
            font.weight: Font.Medium
        }
    }
}
