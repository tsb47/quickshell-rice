import QtQuick
import Quickshell
import "."

Item {
    id: root
    property var editor
    property var stats
    readonly property string screenName: editor.ui.screen || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    readonly property var widgets: editor.draft.desktop_widgets.filter(w => w.monitor === "*" || w.monitor === root.screenName || (!w.monitor && root.screenName === (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")))
    readonly property real barHeight: editor.draft.bar_density === "compact" ? Math.max(30, editor.draft.bar_height - 8) : editor.draft.bar_height
    readonly property real barGap: editor.draft.bar_style === "solid" ? 0 : (editor.draft.bar_link_windows ? Math.max(editor.draft.gaps_out, editor.draft.gaps_in) : editor.draft.bar_margin_y)
    SystemClock {
        id: clock
        enabled: SessionActivity.active
        precision: SystemClock.Minutes
    }
    Item {
        id: canvas
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: root.editor.draft.bar_visible && root.editor.draft.bar_position === "top" ? root.barHeight + root.barGap + 12 : 12
        anchors.bottomMargin: root.editor.draft.bar_visible && root.editor.draft.bar_position === "bottom" ? root.barHeight + root.barGap + 12 : 12
        Repeater {
            model: root.widgets
            DesktopWidget {
                id: tile
                required property var modelData
                widget: modelData
                stats: root.stats
                now: clock.date
                editing: true
                awake: SessionActivity.active
                width: Math.min(modelData.width, canvas.width)
                height: Math.min(modelData.height, canvas.height)
                x: modelData.x * (canvas.width - width)
                y: modelData.y * (canvas.height - height)
                border.width: 2
                border.color: root.editor.selectedWidget === modelData.id ? Theme.accent : Theme.border
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.SizeAllCursor
                    property real startX
                    property real startY
                    drag.target: tile
                    drag.minimumX: 0
                    drag.minimumY: 0
                    drag.maximumX: Math.max(0, canvas.width - tile.width)
                    drag.maximumY: Math.max(0, canvas.height - tile.height)
                    onPressed: {
                        root.editor.selectedWidget = tile.modelData.id;
                        startX = tile.x;
                        startY = tile.y;
                    }
                    onReleased: if (Math.abs(startX - tile.x) + Math.abs(startY - tile.y) > .5)
                        root.editor.placeDesktop(tile.modelData.id, tile.x / Math.max(1, canvas.width - tile.width), tile.y / Math.max(1, canvas.height - tile.height))
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    width: 24
                    height: 24
                    radius: 6
                    color: Theme.accent
                    Text {
                        anchors.centerIn: parent
                        text: "↘"
                        color: Theme.bg
                        font.pixelSize: Theme.typeSubtitle
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.SizeFDiagCursor
                        property point start
                        property real initialWidth
                        property real initialHeight
                        onPressed: event => {
                            root.editor.selectedWidget = tile.modelData.id;
                            start = mapToItem(canvas, event.x, event.y);
                            initialWidth = tile.width;
                            initialHeight = tile.height;
                        }
                        onPositionChanged: event => {
                            if (!pressed)
                                return;
                            const p = mapToItem(canvas, event.x, event.y);
                            tile.width = Math.max(160, Math.min(800, canvas.width - tile.x, initialWidth + p.x - start.x));
                            tile.height = Math.max(100, Math.min(600, canvas.height - tile.y, initialHeight + p.y - start.y));
                        }
                        onReleased: root.editor.sizeDesktop(tile.modelData.id, tile.width, tile.height, tile.x / Math.max(1, canvas.width - tile.width), tile.y / Math.max(1, canvas.height - tile.height))
                    }
                }
            }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: toolbar.implicitWidth + 32
        height: 64
        radius: Theme.windowRadius
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        Row {
            id: toolbar
            anchors.centerIn: parent
            spacing: 12
            SectionLabel {
                text: "Drag to move · Corner to resize"
                height: 36
                verticalAlignment: Text.AlignVCenter
            }
            ActionButton {
                text: "Back to Stage"
                onClicked: root.editor.arranging = false
            }
            ActionButton {
                text: "Undo"
                enabled: root.editor.settings.canUndo
                onClicked: root.editor.revert()
            }
        }
    }
}
