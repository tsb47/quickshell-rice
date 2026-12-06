import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    property var settings
    property var stats
    property var bar
    property var ui
    property var screenInfo: null
    readonly property bool primaryScreen: !!screenInfo && Quickshell.screens.length > 0 && screenInfo === Quickshell.screens[0]
    readonly property var widgets: (settings.data.desktop_widgets || []).filter(w => w.monitor === "*" || w.monitor === (screenInfo ? screenInfo.name : "") || (!w.monitor && root.primaryScreen))
    readonly property var monitorState: DesktopState.monitors.find(m => m.name === (screenInfo ? screenInfo.name : "")) || null
    readonly property bool fullscreen: !!monitorState && !!monitorState.activeWorkspace && DesktopState.clients.some(w => w.monitor === monitorState.id && w.workspace.id === monitorState.activeWorkspace.id && w.fullscreen === 2)
    visible: settings.data.desktop_visible && root.widgets.length > 0 && !ui.wallpaperPickerOpen && !(ui.stageEditor && ui.stageEditor.arranging) && !root.fullscreen
    screen: screenInfo
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "rice-desktop-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    SystemClock {
        id: clock
        enabled: SessionActivity.screenActive(root.screen ? root.screen.name : "")
        precision: root.widgets.some(w => w.type === "clock" && w.settings && w.settings.seconds) ? SystemClock.Seconds : SystemClock.Minutes
    }
    Item {
        id: canvas
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.topMargin: root.bar.visible && !root.bar.atBottom ? root.bar.height + root.bar.margins.top + 12 : 12
        anchors.bottomMargin: root.bar.visible && root.bar.atBottom ? root.bar.height + root.bar.margins.bottom + 12 : 12
        Item {
            id: gridLayer
            anchors.fill: parent
            visible: root.settings.data.desktop_grid
            readonly property int spacing: Math.max(16, Math.round(root.settings.data.desktop_grid_size || 40))
            Repeater {
                model: Math.ceil(gridLayer.width / gridLayer.spacing) + 1
                Rectangle {
                    required property int index
                    x: index * gridLayer.spacing
                    y: 0
                    width: 1
                    height: gridLayer.height
                    color: index % 5 === 0 ? Theme.ink(0.11) : Theme.ink(0.055)
                }
            }
            Repeater {
                model: Math.ceil(gridLayer.height / gridLayer.spacing) + 1
                Rectangle {
                    required property int index
                    x: 0
                    y: index * gridLayer.spacing
                    width: gridLayer.width
                    height: 1
                    color: index % 5 === 0 ? Theme.ink(0.11) : Theme.ink(0.055)
                }
            }
        }
        Repeater {
            model: root.widgets
            Item {
                id: tile
                required property var modelData
                readonly property bool interactive: ["calendar", "media", "ryoku"].indexOf(modelData.type) >= 0
                readonly property bool controls: root.ui.desktopWidgetControls === modelData.id
                property double lastPress: 0
                function gridSize() {
                    return Math.max(16, Math.round(root.settings.data.desktop_grid_size || 40));
                }
                function snap(value) {
                    return root.settings.data.desktop_grid ? Math.round(value / gridSize()) * gridSize() : value;
                }
                function commitGeometry() {
                    tile.x = Math.max(0, Math.min(canvas.width - tile.width, snap(tile.x)));
                    tile.y = Math.max(0, Math.min(canvas.height - tile.height, snap(tile.y)));
                    const list = root.settings.data.desktop_widgets.map(w => w.id === modelData.id ? Object.assign({}, w, {
                            x: Math.max(0, Math.min(1, tile.x / Math.max(1, canvas.width - tile.width))),
                            y: Math.max(0, Math.min(1, tile.y / Math.max(1, canvas.height - tile.height))),
                            width: Math.round(tile.width),
                            height: Math.round(tile.height)
                        }) : w);
                    root.settings.change("desktop_widgets", list);
                }
                function openSettings() {
                    root.ui.editDesktopWidget(modelData.id, root.screen ? root.screen.name : "");
                }
                width: Math.min(modelData.width, parent.width)
                height: Math.min(modelData.height, parent.height)
                x: Math.round(modelData.x * (parent.width - width))
                y: Math.round(modelData.y * (parent.height - height))
                DesktopWidget {
                    anchors.fill: parent
                    widget: tile.modelData
                    stats: root.stats
                    now: clock.date
                    awake: SessionActivity.screenActive(root.screen ? root.screen.name : "")
                    hiddenBehindFullscreen: root.fullscreen
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: tile.interactive
                    acceptedButtons: Qt.LeftButton
                    Accessible.role: Accessible.Button
                    Accessible.name: "Desktop widget"
                    Accessible.description: "Double-click to show controls"
                    onPressed: mouse => {
                        mouse.accepted = false;
                        const now = Date.now();
                        let interval = 400;
                        try {
                            if (Qt.styleHints && Qt.styleHints.mouseDoubleClickInterval)
                                interval = Qt.styleHints.mouseDoubleClickInterval;
                        } catch (e) {}
                        if (now - tile.lastPress < interval) {
                            tile.lastPress = 0;
                            root.ui.toggleDesktopWidgetControls(tile.modelData.id);
                        } else
                            tile.lastPress = now;
                    }
                    onReleased: mouse => mouse.accepted = false
                    onClicked: mouse => mouse.accepted = false
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    Accessible.role: Accessible.Button
                    Accessible.name: "Widget settings"
                    onClicked: tile.openSettings()
                }
                MouseArea {
                    anchors.fill: parent
                    visible: !tile.interactive
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.SizeAllCursor
                    Accessible.role: Accessible.Button
                    Accessible.name: "Move desktop widget"
                    drag.target: tile
                    drag.minimumX: 0
                    drag.minimumY: 0
                    drag.maximumX: Math.max(0, canvas.width - tile.width)
                    drag.maximumY: Math.max(0, canvas.height - tile.height)
                    property bool moved: false
                    onPressed: moved = false
                    onPositionChanged: if (drag.active)
                        moved = true
                    onReleased: if (moved)
                        tile.commitGeometry()
                    onDoubleClicked: root.ui.toggleDesktopWidgetControls(tile.modelData.id)
                }
                Item {
                    anchors.fill: parent
                    clip: true
                    opacity: tile.controls ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Motion.duration(110)
                            easing.type: Easing.OutCubic
                        }
                    }
                    WidgetHandle {
                        id: gripHandle
                        kind: "grip"
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: 4
                        hovered: gripArea.containsMouse || gripArea.drag.active
                        active: gripArea.drag.active
                    }
                    MouseArea {
                        id: gripArea
                        anchors.fill: gripHandle
                        hoverEnabled: true
                        cursorShape: Qt.SizeAllCursor
                        Accessible.name: "Move widget"
                        drag.target: tile
                        drag.minimumX: 0
                        drag.minimumY: 0
                        drag.maximumX: Math.max(0, canvas.width - tile.width)
                        drag.maximumY: Math.max(0, canvas.height - tile.height)
                        property bool moved: false
                        onPressed: moved = false
                        onPositionChanged: if (drag.active)
                            moved = true
                        onReleased: if (moved)
                            tile.commitGeometry()
                    }
                    WidgetHandle {
                        id: gearHandle
                        kind: "settings"
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 4
                        hovered: gearArea.containsMouse
                        active: root.ui.desktopWidgetEditing === tile.modelData.id
                    }
                    MouseArea {
                        id: gearArea
                        anchors.fill: gearHandle
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.name: "Widget settings"
                        onClicked: tile.openSettings()
                    }
                    WidgetHandle {
                        id: gridHandle
                        kind: "grid"
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: 4
                        hovered: gridArea.containsMouse
                        active: root.settings.data.desktop_grid
                    }
                    MouseArea {
                        id: gridArea
                        anchors.fill: gridHandle
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.name: root.settings.data.desktop_grid ? "Hide desktop grid" : "Show desktop grid"
                        onClicked: root.settings.change("desktop_grid", !root.settings.data.desktop_grid)
                    }
                    WidgetHandle {
                        id: resizeHandle
                        kind: "resize"
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 4
                        hovered: resizeArea.containsMouse || resizeArea.drag.active
                        active: resizeArea.drag.active
                    }
                    MouseArea {
                        id: resizeArea
                        anchors.fill: resizeHandle
                        hoverEnabled: true
                        cursorShape: Qt.SizeFDiagCursor
                        Accessible.name: "Resize widget"
                        property point start
                        property real initialWidth
                        property real initialHeight
                        onPressed: event => {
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
                        onReleased: tile.commitGeometry()
                    }
                }
            }
        }
    }
}
