import QtQuick
import "."

// Compact labelled meter used by the power drawer for live system readings.
Item {
    id: root

    property string label: ""
    property string value: ""
    property real fraction: 0
    property color tint: Theme.accent
    implicitHeight: 34

    Text {
        id: caption
        anchors.left: parent.left
        anchors.top: parent.top
        text: root.label
        color: Theme.faint
        font.family: Theme.font
        font.pixelSize: Theme.typeSmall
        font.weight: Font.DemiBold
        font.letterSpacing: 0.7
    }
    Text {
        anchors.right: parent.right
        anchors.top: parent.top
        width: Math.max(0, parent.width - caption.width - 8)
        text: root.value
        color: Theme.text
        font.family: Theme.mono
        font.pixelSize: Theme.typeSmall
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
    }
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 4
        radius: 2
        color: Theme.ink(0.12)
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.fraction))
            height: parent.height
            radius: 2
            color: root.tint
            Behavior on width {
                NumberAnimation {
                    duration: Motion.duration(180)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
