import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.TextField {
    id: root
    implicitHeight: Theme.rowHeight
    color: Theme.text
    placeholderTextColor: Theme.faint
    selectionColor: Theme.accent
    selectedTextColor: Theme.bg
    font.family: Theme.font
    font.pixelSize: 13
    leftPadding: 10
    rightPadding: 10
    selectByMouse: true
    background: Rectangle {
        radius: Theme.smallRadius
        color: root.activeFocus ? Theme.controlActive
            : root.hovered ? Theme.controlHover
            : Theme.control
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : Theme.hairline
    }
}
