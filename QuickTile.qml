import QtQuick
import QtQuick.Controls as Controls
import "."

// Compact square-ish tile for quick toggles in the settings drawer.
Controls.AbstractButton {
    id: root

    property string symbol: ""
    property string label: ""
    property string meta: ""
    property bool active: false
    property color tint: Theme.accent

    signal secondaryClicked

    implicitHeight: 76
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    Accessible.role: Accessible.CheckBox
    Accessible.checked: active
    opacity: enabled ? 1 : 0.45

    background: Rectangle {
        radius: Theme.smallRadius
        color: root.active ? Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.18) : root.down ? Theme.controlActive : root.hovered ? Theme.controlHover : Theme.control
        border.width: 1
        border.color: root.active ? Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.42) : Theme.hairline
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(70)
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: root.secondaryClicked()
    }

    contentItem: Item {
        Column {
            anchors.centerIn: parent
            spacing: 5
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.symbol
                width: 19
                height: 19
                color: root.active ? root.tint : Theme.subtext
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.label
                color: root.active ? Theme.text : Theme.subtext
                font.family: Theme.font
                font.pixelSize: Theme.typeSmall
                font.weight: Font.Medium
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.meta.length > 0
                text: root.meta
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeMicro
            }
        }
    }
}
