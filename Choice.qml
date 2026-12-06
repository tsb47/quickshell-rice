import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.ComboBox {
    id: root
    property var choices: []
    property var value
    signal chosen(var value)
    model: choices
    textRole: "label"
    valueRole: "value"
    currentIndex: Math.max(0, choices.findIndex(c => c.value === value))
    implicitHeight: 33
    implicitWidth: 170
    font.family: Theme.font; font.pixelSize: 13
    palette.buttonText: Theme.text
    palette.text: Theme.text
    palette.window: Theme.panel
    palette.base: Theme.panel
    palette.highlight: Theme.selected
    palette.highlightedText: Theme.text
    onActivated: chosen(currentValue)
    background: Rectangle {
        radius: Theme.smallRadius
        color: root.activeFocus ? Theme.controlActive
            : root.hovered ? Theme.controlHover
            : Theme.control
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : Theme.hairline
    }
    contentItem: Text { leftPadding:12; rightPadding:28; text:root.displayText; elide:Text.ElideRight; verticalAlignment:Text.AlignVCenter; color:Theme.text; font:root.font }
}
