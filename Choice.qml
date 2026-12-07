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
    implicitHeight: Theme.rowHeight
    implicitWidth: 170
    font.family: Theme.font
    font.pixelSize: Theme.typeBody
    palette.buttonText: Theme.text
    palette.text: Theme.text
    palette.window: Theme.panel
    palette.base: Theme.panel
    palette.highlight: Theme.selected
    palette.highlightedText: Theme.text
    // Do not bind currentIndex: ComboBox overwrites it on the first user
    // selection, which permanently broke the binding and left external value
    // changes (new widget, reset to defaults) showing a stale choice.
    function syncIndex() {
        const index = choices.findIndex(c => c.value === value);
        currentIndex = index < 0 ? 0 : index;
    }
    Component.onCompleted: syncIndex()
    onValueChanged: syncIndex()
    onChoicesChanged: syncIndex()
    onActivated: chosen(currentValue)
    background: Rectangle {
        radius: Theme.smallRadius
        color: root.activeFocus ? Theme.controlActive : root.hovered ? Theme.controlHover : Theme.control
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : Theme.hairline
    }
    contentItem: Text {
        leftPadding: 12
        rightPadding: 28
        text: root.displayText
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        color: Theme.text
        font: root.font
    }
}
