import QtQuick
import "."

Column {
    id: root
    property color value: Theme.accent
    property var recent: []
    signal chosen(string value)
    spacing: 8
    function choose(h, s, v) {
        chosen(Qt.hsva(h, s, v, 1).toString());
    }
    function luminance(c) {
        function f(x) {
            return x <= .04045 ? x / 12.92 : Math.pow((x + .055) / 1.055, 2.4);
        }
        return .2126 * f(c.r) + .7152 * f(c.g) + .0722 * f(c.b);
    }
    readonly property real contrast: (Math.max(luminance(value), luminance(Theme.text)) + .05) / (Math.min(luminance(value), luminance(Theme.text)) + .05)
    Row {
        spacing: 8
        Repeater {
            model: [Theme.bg, Theme.panel, Theme.surface, Theme.accent, Theme.secondary, Theme.tertiary, Theme.text]
            Rectangle {
                required property color modelData
                width: 28
                height: 28
                radius: 6
                color: modelData
                border.width: 1
                border.color: Theme.border
                Accessible.role: Accessible.Button
                Accessible.name: "Use colour " + modelData.toString()
                Accessible.onPressAction: root.chosen(parent.modelData.toString())
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(parent.modelData.toString())
                }
            }
        }
    }
    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: root.recent
            Rectangle {
                required property string modelData
                width: 24
                height: 24
                radius: 5
                color: modelData
                border.width: 1
                border.color: Theme.border
                Accessible.role: Accessible.Button
                Accessible.name: "Use recent colour " + modelData
                Accessible.onPressAction: root.chosen(parent.modelData)
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(parent.modelData)
                }
            }
        }
    }
    SectionLabel {
        text: "Hue"
    }
    HSlider {
        width: parent.width
        label: "Hue"
        from: 0
        to: 1
        stepSize: .005
        value: Math.max(0, root.value.hsvHue)
        onMoved: v => root.choose(v, root.value.hsvSaturation, root.value.hsvValue)
    }
    SectionLabel {
        text: "Saturation"
    }
    HSlider {
        width: parent.width
        label: "Saturation"
        from: 0
        to: 1
        stepSize: .01
        value: root.value.hsvSaturation
        onMoved: v => root.choose(Math.max(0, root.value.hsvHue), v, root.value.hsvValue)
    }
    SectionLabel {
        text: "Brightness"
    }
    HSlider {
        width: parent.width
        label: "Colour brightness"
        from: 0
        to: 1
        stepSize: .01
        value: root.value.hsvValue
        onMoved: v => root.choose(Math.max(0, root.value.hsvHue), root.value.hsvSaturation, v)
    }
    Rectangle {
        width: parent.width
        height: 38
        radius: 6
        color: root.value
        Text {
            anchors.centerIn: parent
            text: "Text contrast " + root.contrast.toFixed(1) + ":1"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeBody
        }
    }
    SectionLabel {
        visible: root.contrast < 4.5
        text: "Low contrast with the current text colour"
        color: Theme.yellow
    }
}
