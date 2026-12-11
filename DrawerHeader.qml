import QtQuick
import "."

// Shared heading for the edge drawers. Keeping the close affordance in one
// place means the three sheets stop drifting apart in spacing and behaviour.
Row {
    id: root

    property string label: ""
    property string title: ""
    property bool closeVisible: true
    property var ui

    width: parent ? parent.width : implicitWidth
    spacing: 8

    Column {
        width: Math.max(0, parent.width - (root.closeVisible ? 84 : 0))
        spacing: 2
        SectionLabel {
            text: root.label
        }
        Text {
            visible: root.title.length > 0
            width: parent.width
            text: root.title
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeLarge
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
    }
    ActionButton {
        visible: root.closeVisible
        text: "Close"
        symbol: "close"
        anchors.verticalCenter: parent.verticalCenter
        onClicked: if (root.ui)
            root.ui.closeDrawer()
    }
}
