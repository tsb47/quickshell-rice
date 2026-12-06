import QtQuick
Item {
    id: root
    property string label
    property bool value
    signal changed(bool value)
    implicitHeight: 36
    SectionLabel { text:root.label; width:parent.width-64; anchors.verticalCenter:parent.verticalCenter; elide:Text.ElideRight }
    Toggle { anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter; checked:root.value; label:root.label; onToggled:root.changed(!root.value) }
}
