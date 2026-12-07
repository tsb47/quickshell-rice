import QtQuick
import Quickshell
import Quickshell.Wayland
import "."

// An edge drawer is three surfaces:
//   * a thin, always-mapped sensor strip along the whole edge,
//   * a small, always-mapped hotspot at the edge centre that draws the
//     pop-out handle and keeps the hover alive while the pointer moves inward,
//   * the glass sheet itself, mapped only while it is open or sliding out.
// Keeping the sheet separate avoids dynamic input masks, so it is fully
// interactive the moment it appears.
Item {
    id: root

    property var ui
    property string drawerId: ""
    property string edge: "right"          // left | right | bottom
    property var screenInfo: null
    property Component content: null
    property bool drawerEnabled: true
    property int thickness: 356
    property int topInset: 10
    property int bottomInset: 10
    property int sideGap: 10
    property int openDelay: 160
    property real motionScale: 1.0
    property bool showHandle: true
    property string handleSymbol: ""
    property string handleLabel: ""

    readonly property bool atBottom: edge === "bottom"
    readonly property bool atLeft: edge === "left"
    readonly property bool atRight: edge === "right"
    readonly property int edgeThickness: 5
    readonly property string screenName: screenInfo ? screenInfo.name : ""
    readonly property bool open: !!ui && ui.drawer === drawerId && ui.drawerScreen === screenName
    readonly property bool sensorNear: near
    readonly property int contentWidth: contentWindow.width
    readonly property int contentHeight: contentWindow.height
    // Slightly longer, softer travel than a plain OutCubic. The depth factor
    // keeps the shallow media sheet from feeling quicker than the side sheets.
    readonly property real safeMotion: Math.max(0.6, Math.min(1.5, motionScale))
    readonly property int openSlideMs: Math.max(120, Math.round((170 + root.thickness * 0.28) * root.safeMotion))
    readonly property int closeSlideMs: Math.max(90, Math.round((125 + root.thickness * 0.20) * root.safeMotion))

    property bool near: false
    property real slide: 0
    property real contentReveal: 0
    property bool cardHovered: false

    Behavior on slide {
        NumberAnimation {
            duration: Motion.duration(root.open ? root.openSlideMs : root.closeSlideMs)
            easing.type: root.open ? Easing.OutQuint : Easing.InOutCubic
        }
    }
    Behavior on contentReveal {
        NumberAnimation {
            duration: Motion.duration(root.open ? Math.round(240 * root.safeMotion) : 120)
            easing.type: Easing.OutCubic
        }
    }

    function scheduleClose() {
        if (!root.open || root.cardHovered)
            return;
        closeTimer.restart();
    }

    onOpenChanged: {
        root.near = false;
        openTimer.stop();
        root.cardHovered = false;
        closeTimer.stop();
        slide = open ? 1 : 0;
        contentReveal = open ? 1 : 0;
    }

    // The glass sheet -------------------------------------------------------
    PanelWindow {
        id: contentWindow
        screen: root.screenInfo
        // Created only while open or sliding; see the note above. Keeping this
        // mapped at login built every drawer body and started its services.
        visible: root.drawerEnabled && !!root.screenInfo && (root.open || root.slide > 0.001)
        color: "transparent"
        focusable: root.open
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-drawer-" + root.drawerId
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        anchors {
            top: !root.atBottom
            bottom: true
            left: root.atLeft || root.atBottom
            right: root.atRight || root.atBottom
        }
        margins {
            top: root.atBottom ? 0 : Math.max(0, root.topInset)
            bottom: root.atBottom ? Math.max(0, root.bottomInset) - root.thickness * (1 - root.slide) : Math.max(0, root.sideGap)
            left: root.atBottom ? Math.max(0, root.sideGap) : root.atLeft ? -root.thickness * (1 - root.slide) : 0
            right: root.atBottom ? Math.max(0, root.sideGap) : root.atRight ? -root.thickness * (1 - root.slide) : 0
        }
        implicitWidth: root.atBottom ? 800 : root.thickness
        implicitHeight: root.atBottom ? root.thickness : 520

        DrawerSurface {
            id: card
            anchors.fill: parent
            edge: root.edge
            opacity: 1
            focus: root.open
            Keys.onEscapePressed: if (root.ui)
                root.ui.closeDrawer()

            HoverHandler {
                id: cardHover
                onHoveredChanged: {
                    root.cardHovered = hovered;
                    if (hovered)
                        closeTimer.stop();
                    else
                        root.scheduleClose();
                }
            }

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: root.open || root.slide > 0.001 || root.near
                opacity: 0.55 + 0.45 * root.contentReveal
                sourceComponent: root.content
            }
        }
    }

    // The edge strip and pop-out handle ------------------------------------
    function enterEdge() {
        if (!root.drawerEnabled)
            return;
        if (root.ui && root.ui.stage)
            return;
        near = true;
        openTimer.restart();
    }
    function leaveEdge() {
        if (sensorHover.hovered || handleHover.hovered)
            return;
        near = false;
        openTimer.stop();
    }

    // A 5 px strip along the whole edge. No mask is needed because the window
    // itself is thin, and it is independent of the drawer's visibility.
    PanelWindow {
        id: edgeSensor
        screen: root.screenInfo
        visible: root.drawerEnabled && !!root.screenInfo && !root.open && root.slide <= 0.001
        color: "transparent"
        focusable: false
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-drawer-edge-" + root.drawerId
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        anchors {
            top: !root.atBottom
            bottom: true
            left: root.atLeft || root.atBottom
            right: root.atRight || root.atBottom
        }
        margins.top: 0
        margins.bottom: 0
        // Keep the bottom strip out of the side-strip corners. Otherwise both
        // the bottom and side sensors start their open timers in the same 5x5
        // corner and the drawers open in sequence.
        margins.left: root.atBottom ? root.edgeThickness : 0
        margins.right: root.atBottom ? root.edgeThickness : 0
        implicitWidth: root.atBottom ? 800 : root.edgeThickness
        implicitHeight: root.atBottom ? root.edgeThickness : 520

        Item {
            anchors.fill: parent
            Accessible.role: Accessible.Button
            Accessible.name: "Open " + (root.handleLabel || root.drawerId) + " drawer"
            Accessible.onPressAction: if (root.ui)
                root.ui.toggleDrawer(root.drawerId, root.screenName)
            HoverHandler {
                id: sensorHover
                onHoveredChanged: if (hovered)
                    root.enterEdge()
                else
                    root.leaveEdge()
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: if (root.ui)
                    root.ui.toggleDrawer(root.drawerId, root.screenName)
            }
        }
    }

    // The visible tab. The window stays mapped so its input region is stable;
    // the pill itself fades in only while the edge is hovered.
    PanelWindow {
        id: edgeHandle
        property real reveal: root.near ? 1 : 0
        screen: root.screenInfo
        visible: root.drawerEnabled && !!root.screenInfo && root.showHandle && !root.open && root.slide <= 0.001
        color: "transparent"
        focusable: false
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "rice-drawer-handle-" + root.drawerId
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        // Keep the outer sensor strip out of the tab's input region. Otherwise
        // the tab maps under the pointer and starves the edge sensor, which
        // makes the open timer restart forever.
        mask: Region {
            x: root.atLeft ? root.edgeThickness : 0
            y: 0
            width: root.atBottom ? 196 : 43
            height: root.atBottom ? 43 : 132
        }

        Behavior on reveal {
            NumberAnimation {
                duration: Motion.duration(Math.round(190 * root.safeMotion))
                easing.type: Easing.OutBack
                easing.overshoot: 1.12
            }
        }

        anchors {
            top: !root.atBottom
            bottom: root.atBottom
            left: root.atLeft || root.atBottom
            right: root.atRight
        }
        margins {
            top: root.atBottom ? 0 : Math.max(0, Math.round((root.screenInfo ? root.screenInfo.height - 132 : 0) / 2))
            bottom: 0
            left: root.atBottom ? Math.max(0, Math.round((root.screenInfo ? root.screenInfo.width - 196 : 0) / 2)) : 0
            right: 0
        }
        implicitWidth: root.atBottom ? 196 : 48
        implicitHeight: root.atBottom ? 48 : 132

        Item {
            anchors.fill: parent
            Accessible.role: Accessible.Button
            Accessible.name: "Open " + (root.handleLabel || root.drawerId) + " drawer"
            Accessible.onPressAction: if (root.ui)
                root.ui.toggleDrawer(root.drawerId, root.screenName)
            HoverHandler {
                id: handleHover
                onHoveredChanged: if (hovered)
                    root.enterEdge()
                else
                    root.leaveEdge()
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: if (root.ui)
                    root.ui.toggleDrawer(root.drawerId, root.screenName)
            }

            Rectangle {
                id: handle
                anchors.fill: parent
                anchors.margins: 4
                radius: root.atBottom ? height / 2 : Theme.radius
                opacity: edgeHandle.reveal
                scale: 0.82 + 0.18 * edgeHandle.reveal
                color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, Math.min(0.95, Theme.panelAlpha + 0.16))
                border.width: 1
                border.color: Theme.accentFill(0.38)

                Row {
                    visible: root.atBottom
                    anchors.centerIn: parent
                    spacing: 7
                    Icon {
                        name: root.handleSymbol
                        width: 15
                        height: 15
                        color: Theme.accent
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: root.handleLabel || "Open"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.typeSmall
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Icon {
                    visible: !root.atBottom
                    anchors.centerIn: parent
                    name: root.handleSymbol
                    width: 17
                    height: 17
                    color: Theme.accent
                }
                Rectangle {
                    visible: !root.atBottom
                    width: 2
                    height: 18
                    radius: 1
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 9
                    color: Theme.accentFill(0.42)
                }
            }
        }
    }

    Timer {
        id: openTimer
        interval: root.openDelay
        onTriggered: if (root.near && root.ui && !root.open)
            root.ui.openDrawer(root.drawerId, root.screenName)
    }

    Timer {
        id: closeTimer
        interval: 560
        onTriggered: if (!root.cardHovered && root.ui && root.open)
            root.ui.closeDrawer()
    }
}
