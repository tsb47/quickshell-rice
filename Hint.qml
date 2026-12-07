import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.ToolTip {
    id: root
    delay: 450
    timeout: 3500
    popupType: Controls.Popup.Window
    closePolicy: Controls.Popup.NoAutoClose
    margins: 8
    padding: 10
    implicitWidth: Math.min(340, hintText.implicitWidth + leftPadding + rightPadding)
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? parent.height + 6 : 0
    contentItem: Text {
        id: hintText
        width: Math.max(0, root.width - root.leftPadding - root.rightPadding)
        text: root.text
        color: Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.typeCompact
        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
    }
    background: Rectangle {
        color: Theme.surface
        radius: Theme.smallRadius
        border.width: 1
        border.color: Theme.border
    }
}
