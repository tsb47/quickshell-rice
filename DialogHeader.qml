import QtQuick
import "."

Item {
    id: root
    property string symbol: ""
    property string glyph: ""
    property string title: ""
    property string meta: ""
    property string detail: ""
    property Component trailing: null
    property color accent: Theme.accent

    implicitWidth: 320
    implicitHeight: Math.max(tile.height, labels.implicitHeight)

    Rectangle {
        id: tile
        width: 36
        height: 36
        radius: Theme.smallRadius
        color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12)
        border.width: 1
        border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.28)
        Icon {
            anchors.centerIn: parent
            visible: root.symbol.length > 0
            name: root.symbol
            width: 16
            height: 16
            color: root.accent
        }
        Text {
            anchors.centerIn: parent
            visible: root.symbol.length === 0 && root.glyph.length > 0
            text: root.glyph
            color: root.accent
            font.family: Theme.mono
            font.pixelSize: Theme.typeHero
        }
    }

    Column {
        id: labels
        anchors.left: tile.right
        anchors.leftMargin: 10
        anchors.right: trailingLoader.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        Row {
            width: parent.width
            spacing: 8
            Text {
                id: titleText
                text: root.title
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.typeSubtitle
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                width: Math.min(implicitWidth, Math.max(0, parent.width - (detailPill.visible ? detailPill.width + 8 : 0)))
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                id: detailPill
                visible: root.detail.length > 0
                width: detailText.implicitWidth + 14
                height: detailText.implicitHeight + 6
                radius: height / 2
                color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.16)
                border.width: 1
                border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.30)
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    id: detailText
                    anchors.centerIn: parent
                    text: root.detail
                    color: root.accent
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCaption
                    font.weight: Font.DemiBold
                }
            }
        }

        Text {
            visible: root.meta.length > 0
            width: parent.width
            text: root.meta.toUpperCase()
            color: Theme.faint
            font.family: Theme.font
            font.pixelSize: Theme.typeCaption
            font.weight: Font.DemiBold
            font.letterSpacing: 1.2
            elide: Text.ElideRight
        }
    }

    Loader {
        id: trailingLoader
        sourceComponent: root.trailing
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
    }
}
