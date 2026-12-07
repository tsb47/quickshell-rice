import QtQuick
import QtQuick.Layouts
import "Schema.js" as Schema
import "."

Rectangle {
    id: root
    property var draft
    signal picked(string id)
    readonly property color previewSurface: draft.theme_bar_override ? draft.bar_background : Theme.panel
    readonly property color previewFill: Qt.rgba(previewSurface.r, previewSurface.g, previewSurface.b, draft.bar_opacity)
    readonly property real previewRadius: Math.min(Theme.windowRadius, draft.bar_link_windows ? draft.rounding : draft.bar_radius)

    Layout.fillWidth: true
    implicitHeight: 42
    radius: draft.bar_style === "solid" ? 0 : previewRadius
    color: draft.bar_style === "islands" ? "transparent" : previewFill
    border.width: draft.bar_style === "islands" ? 0 : draft.bar_border
    border.color: Theme.border
    Row {
        anchors.fill: parent
        anchors.margins: 5
        spacing: 8
        Repeater {
            model: ["left", "center", "right"]
            Item {
                required property string modelData
                width: (parent.width - 16) / 3
                height: parent.height
                Rectangle {
                    visible: root.draft.bar_style === "islands" && root.draft.bar_island_mode === "groups" && miniRow.implicitWidth > 0
                    anchors.centerIn: parent
                    width: miniRow.implicitWidth + 24
                    height: parent.height
                    radius: root.previewRadius
                    color: root.previewFill
                    border.width: root.draft.bar_border
                    border.color: Theme.border
                }
                Row {
                    id: miniRow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 2
                    Repeater {
                        model: root.draft.bar_layout[parent.parent.modelData]
                        BarButton {
                            id: mini
                            required property string modelData
                            quiet: true
                            implicitWidth: Math.min(36, (root.width / 3 - 30) / Math.max(1, root.draft.bar_layout[parent.parent.modelData].length))
                            implicitHeight: 30
                            symbol: modelData === "dictation" ? "mic" : modelData === "weather" ? "" : modelData
                            iconSize: 15
                            tooltip: "Configure " + Schema.names[modelData]
                            onClicked: root.picked(modelData)
                            background: Rectangle {
                                readonly property bool capsule: root.draft.bar_style === "islands" && root.draft.bar_island_mode === "modules"
                                color: capsule ? root.previewFill : "transparent"
                                radius: root.previewRadius
                                border.width: mini.activeFocus ? 1 : capsule ? root.draft.bar_border : 0
                                border.color: mini.activeFocus ? Theme.accent : Theme.border
                            }
                        }
                    }
                }
            }
        }
    }
}
