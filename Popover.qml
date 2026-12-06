import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

PanelWindow {
    id: root
    property Item target
    property var host
    property string popupId: ""
    property var ui
    property string screenName: ""
    property Component content
    readonly property var loadedContent: loader.item
    property int contentWidth: 360
    property bool alignRight: true
    property real cardX: 12
    property bool pointerInside: false
    readonly property bool targetHovered: !!target && target.hovered === true
    readonly property bool shown: popupId.length > 0 && ui.active === popupId && ui.screen === screenName
    readonly property bool atBottom: !!host && host.atBottom
    readonly property real barBottom: host && host.visible ? (atBottom ? host.margins.bottom : host.margins.top) + host.height : 0
    readonly property int verticalGap: 14
    readonly property real cardY: atBottom ? Math.max(verticalGap, height - frame.height - verticalGap) : verticalGap
    screen: host ? host.screen : null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    margins.top: atBottom ? 0 : barBottom
    margins.bottom: atBottom ? barBottom : 0
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || frame.opacity > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-popover"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    HyprlandFocusGrab {
        windows: root.host && root.host.visible ? [root, root.host] : [root]
        active: root.shown
        onCleared: if (root.shown)
            root.ui.close()
    }
    // The surface starts below the bar, keeping module switching one-click.

    function positionCard() {
        // Centre under the selected button, then clamp so the card never leaves the screen.
        let x = (root.width - frame.width) / 2;
        if (target && host && host.visible) {
            const point = target.mapToItem(host.contentItem, 0, 0);
            x = host.margins.left + point.x + (target.width - frame.width) / 2;
        }
        cardX = Math.max(12, Math.min(root.width - frame.width - 12, x));
        if (shown)
            frame.forceActiveFocus();
    }
    function updateAutoClose() {
        if (!shown || !ui || ui.pinned) {
            autoClose.stop();
            return;
        }
        if (pointerInside || targetHovered) {
            autoClose.stop();
            return;
        }
        if (surfaceHover.hovered) {
            autoClose.restart();
            return;
        }
        autoClose.stop();
    }
    onPointerInsideChanged: Qt.callLater(root.updateAutoClose)
    onTargetHoveredChanged: Qt.callLater(root.updateAutoClose)
    onShownChanged: {
        root.updateAutoClose();
        if (shown)
            Qt.callLater(positionCard);
    }
    Timer {
        id: autoClose
        interval: 260
        onTriggered: if (root.shown && root.ui && !root.ui.pinned && !root.pointerInside && !root.targetHovered && surfaceHover.hovered)
            root.ui.close()
    }
    onTargetChanged: if (shown)
        Qt.callLater(positionCard)
    onPopupIdChanged: if (shown)
        Qt.callLater(positionCard)
    onWidthChanged: if (shown)
        Qt.callLater(positionCard)
    Connections {
        target: root.host
        function onHeightChanged() {
            if (root.shown)
                Qt.callLater(root.positionCard);
        }
        function onWidthChanged() {
            if (root.shown)
                Qt.callLater(root.positionCard);
        }
    }

    MouseArea {
        anchors.fill: parent
        Accessible.role: Accessible.Button
        Accessible.name: "Dismiss popup"
        onPressed: root.ui.close()
        HoverHandler {
            id: surfaceHover
            onHoveredChanged: root.updateAutoClose()
        }
    }
    FocusScope {
        id: frame
        x: root.cardX
        y: root.cardY + (1 - opacity) * (root.atBottom ? 4 : -4)
        width: Math.min(root.contentWidth, root.width - 24)
        height: Math.min(loader.item ? loader.item.implicitHeight : 200, root.height - 16)
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.94
        transformOrigin: root.atBottom ? Item.Bottom : Item.Top
        focus: root.shown
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.duration(root.shown ? 140 : 90)
                easing.type: root.shown ? Easing.OutCubic : Easing.InCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Motion.duration(root.shown ? 170 : 110)
                easing.type: root.shown ? Easing.OutBack : Easing.InCubic
                easing.overshoot: 1.08
            }
        }
        Keys.onEscapePressed: root.ui.close()
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            y: 2
            radius: Theme.windowRadius + 2
            color: "#1c000000"
        }
        MouseArea {
            anchors.fill: parent
            onPressed: event => {
                if (root.ui)
                    root.ui.pinned = true;
                event.accepted = true;
            }
        }
        TapHandler {
            acceptedButtons: Qt.AllButtons
            gesturePolicy: TapHandler.ReleaseWithinBounds
            onPressedChanged: if (pressed && root.ui)
                root.ui.pinned = true
        }
        HoverHandler {
            id: contentHover
            onHoveredChanged: root.pointerInside = hovered
        }
        Loader {
            id: loader
            anchors.fill: parent
            active: root.visible
            sourceComponent: root.content
            onLoaded: Qt.callLater(root.positionCard)
        }
    }
}
