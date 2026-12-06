import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.AbstractButton {
    id: root
    property string label: "Toggle"
    implicitWidth: 48
    implicitHeight: Theme.rowHeight
    checkable: true
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    Accessible.role: Accessible.CheckBox
    Accessible.checked: checked
    opacity: enabled ? 1 : 0.45
    background: Rectangle {
        anchors.centerIn: parent
        width: 40
        height: 22
        radius: 11
        color: root.checked ? Theme.accent : Theme.control
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : Theme.hairline
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(70)
            }
        }
        Rectangle {
            width: 16
            height: 16
            radius: 8
            y: 3
            x: root.checked ? parent.width - width - 3 : 3
            color: root.checked ? Theme.bg : Theme.text
            Behavior on x {
                NumberAnimation {
                    duration: Motion.duration(70)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
