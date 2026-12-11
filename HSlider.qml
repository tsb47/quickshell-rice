import QtQuick
import QtQuick.Controls as Controls
import "."

Item {
    id: root
    property real value: 0.5
    property real from: 0
    property real to: 1
    property real stepSize: 0.01
    property string label: "Adjust value"
    signal moved(real value)
    implicitHeight: 32
    implicitWidth: 180
    Controls.Slider {
        id: slider
        anchors.fill: parent
        from: root.from
        to: root.to
        value: root.value
        stepSize: root.stepSize
        snapMode: Controls.Slider.SnapAlways
        focusPolicy: Qt.StrongFocus
        wheelEnabled: activeFocus
        Accessible.name: root.label
        onMoved: root.moved(value)
        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.availableWidth
            height: 4
            radius: 2
            color: Theme.control
            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: 2
                color: root.enabled ? Theme.accent : Theme.faint
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: 14
            height: 14
            radius: 7
            color: slider.pressed ? Theme.accent : Theme.text
            border.width: slider.activeFocus ? 2 : 1
            border.color: slider.activeFocus ? Theme.accent : Theme.hairlineStrong
        }
    }
    // Dragging breaks the internal value binding. Mirror external changes when
    // the handle is idle so a seek that finishes still moves the knob.
    Connections {
        target: root
        function onValueChanged() {
            if (!slider.pressed && slider.value !== root.value)
                slider.value = root.value;
        }
    }
}
