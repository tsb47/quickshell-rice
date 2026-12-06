import QtQuick
import QtQuick.Layouts
import "."

Column {
    id: root
    property string label
    property real value
    property real from: 0
    property real to: 100
    property real step: 1
    property string unit: ""
    property bool percent: false
    signal changed(real value)
    spacing: 5
    function textFor(number) {
        return String(Math.round(number * (percent ? 100 : 1)));
    }
    SectionLabel {
        text: root.label
    }
    RowLayout {
        width: parent.width
        spacing: 10
        HSlider {
            Layout.fillWidth: true
            value: root.value
            from: root.from
            to: root.to
            stepSize: root.step
            label: root.label
            onMoved: value => root.changed(Math.round(value / root.step) * root.step)
        }
        Field {
            id: field
            Layout.preferredWidth: 68
            Accessible.name: root.label
            font.family: Theme.mono
            horizontalAlignment: TextInput.AlignHCenter
            text: root.textFor(root.value)
            validator: IntValidator {
                bottom: Math.round(root.from * (root.percent ? 100 : 1))
                top: Math.round(root.to * (root.percent ? 100 : 1))
            }
            onTextEdited: if (acceptableInput)
                root.changed(Number(text) / (root.percent ? 100 : 1))
            onEditingFinished: {
                if (acceptableInput)
                    root.changed(Number(text) / (root.percent ? 100 : 1));
                field.text = root.textFor(root.value);
            }
            onActiveFocusChanged: if (!activeFocus)
                field.text = root.textFor(root.value)
            // `text` is an initial binding only: typing replaces it, so mirror
            // external value changes explicitly instead of silently going stale.
            Connections {
                target: root
                function onValueChanged() {
                    if (!field.activeFocus)
                        field.text = root.textFor(root.value);
                }
            }
        }
        SectionLabel {
            text: root.percent ? "%" : root.unit
            Layout.preferredWidth: 22
        }
    }
}
