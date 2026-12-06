import QtQuick
import "."

Item {
    id: root
    property string label
    property bool value
    signal changed(bool value)
    implicitHeight: Theme.rowHeight
    SectionLabel {
        text: root.label
        width: parent.width - 64
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
    }
    Toggle {
        id: control
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: root.value
        label: root.label
        // Toggle owns the visual state while clicked (checkable), so the
        // switch animates immediately; the model echoes the value back.
        onCheckedChanged: if (control.checked !== root.value)
            root.changed(control.checked)
    }
    Connections {
        target: root
        function onValueChanged() {
            if (control.checked !== root.value)
                control.checked = root.value;
        }
    }
}
