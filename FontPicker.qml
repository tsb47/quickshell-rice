import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.ComboBox {
    id: root

    property var fonts: []
    property string value: ""
    signal chosen(string font)

    readonly property int selectedIndex: Math.max(0, fonts.indexOf(value))

    model: fonts
    implicitWidth: 360
    implicitHeight: 40
    padding: 0
    font.family: Theme.font
    font.pixelSize: 14

    Component.onCompleted: currentIndex = selectedIndex
    onValueChanged: currentIndex = selectedIndex
    onActivated: function(index) {
        if (index >= 0 && index < fonts.length) root.chosen(String(fonts[index]));
    }

    background: Rectangle {
        radius: Theme.smallRadius
        color: root.activeFocus ? Theme.controlActive
            : root.hovered ? Theme.controlHover
            : Theme.control
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : Theme.hairline
    }

    contentItem: Text {
        leftPadding: 12
        rightPadding: 30
        text: root.value || (root.fonts.length ? root.fonts[0] : "")
        color: Theme.text
        font.family: root.value || Theme.font
        font.pixelSize: 14
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    indicator: Text {
        x: root.width - width - 12
        y: (root.height - height) / 2
        text: "▾"
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: 12
    }

    delegate: Controls.ItemDelegate {
        id: item
        required property int index
        required property string modelData
        width: ListView.view ? ListView.view.width : root.width
        height: 38
        contentItem: Row {
            spacing: 10
            Text {
                text: item.modelData
                color: item.highlighted ? Theme.accent : Theme.text
                font.family: item.modelData
                font.pixelSize: 15
                elide: Text.ElideRight
                width: Math.max(0, parent.width - sample.width - parent.spacing)
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                id: sample
                text: "Aa 123"
                color: Theme.faint
                font.family: item.modelData
                font.pixelSize: 13
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        background: Rectangle {
            radius: Math.max(2, Theme.smallRadius - 2)
            color: item.highlighted ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16) : "transparent"
        }
    }

    popup: Controls.Popup {
        y: root.height + 6
        width: root.width
        padding: 6
        background: Rectangle {
            radius: Theme.smallRadius
            color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.98)
            border.width: 1
            border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
        }
        contentItem: ListView {
            clip: true
            implicitHeight: Math.min(360, contentHeight)
            model: root.delegateModel
            currentIndex: root.highlightedIndex
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator { }
        }
    }
}
