import QtQuick
import QtQuick.Controls as Controls
import "."

Controls.AbstractButton {
    id: root
    property bool active: false
    property bool accentText: false
    property bool occupied: false
    property string symbol: ""
    property string leading: ""
    property string tooltip: ""
    property int textLimit: 140
    property int fontSize: 13
    property string fontFamily: Theme.font
    property int iconSize: 18
    property color accent: Theme.accent
    property color foreground: Theme.text
    property bool quiet: false
    property real iconLevel: 1
    property bool tooltipSuppressed: false
    // Set while a bar dialog covers this button; the popover already explains
    // the control, so a tooltip would only obscure it.
    property bool tooltipBlocked: false
    property string hoverStyle: ""
    signal rightClicked
    signal middleClicked
    signal scrolled(real delta)
    onHoveredChanged: if (!hovered)
        tooltipSuppressed = false
    onDownChanged: if (down)
        tooltipSuppressed = true
    implicitWidth: Math.max(32, row.implicitWidth + leftPadding + rightPadding)
    implicitHeight: 32
    padding: 8
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    palette.toolTipBase: Theme.surface
    palette.toolTipText: Theme.text
    Accessible.name: tooltip || text
    Hint {
        visible: root.hovered && !root.tooltipSuppressed && !root.tooltipBlocked && root.tooltip.length > 0
        text: root.tooltip
    }
    background: Rectangle {
        radius: root.height / 2
        color: root.quiet ? "transparent" : root.active ? Theme.selected : root.down || root.hovered ? Theme.hover : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(65)
            }
        }
        Rectangle {
            id: hoverLayer
            anchors.fill: parent
            radius: root.hoverStyle === "pill" || root.hoverStyle === "glow" ? height / 2 : Theme.smallRadius
            color: root.hovered ? Theme.barHoverFill(root.hoverStyle) : "transparent"
            border.width: root.hovered && (root.hoverStyle === "pill" || root.hoverStyle === "glow") ? 1 : 0
            border.color: Theme.accentFill(0.38)
            Behavior on color {
                ColorAnimation {
                    duration: Motion.duration(65)
                }
            }
        }
        Rectangle {
            visible: root.hovered && root.hoverStyle === "underline"
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.horizontalCenter: parent.horizontalCenter
            width: 14
            height: 2
            radius: 1
            color: root.accent
        }
        Rectangle {
            visible: root.hovered && root.hoverStyle === "dot"
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            anchors.horizontalCenter: parent.horizontalCenter
            width: 3
            height: 3
            radius: 1.5
            color: root.accent
        }
        Rectangle {
            visible: root.occupied && !root.active
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: 3
            height: 3
            radius: 2
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.72)
        }
        Rectangle {
            visible: root.active
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            anchors.horizontalCenter: parent.horizontalCenter
            width: 12
            height: 2
            radius: 1
            color: root.accent
        }
    }
    contentItem: Row {
        id: row
        spacing: (root.symbol || root.leading) && root.text ? 6 : 0
        Icon {
            visible: root.symbol.length > 0
            name: root.symbol
            level: root.iconLevel
            width: root.iconSize
            height: root.iconSize
            anchors.verticalCenter: parent.verticalCenter
            color: !root.quiet && (root.active || root.accentText) ? root.accent : root.foreground
        }
        Text {
            visible: root.leading.length > 0
            text: root.leading
            width: root.iconSize
            height: root.iconSize
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            anchors.verticalCenter: parent.verticalCenter
            color: !root.quiet && (root.active || root.accentText) ? root.accent : root.foreground
            font.family: Theme.mono
            font.pixelSize: root.iconSize
        }
        Text {
            visible: root.text.length > 0
            text: root.text
            width: Math.min(implicitWidth, root.textLimit)
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
            color: !root.quiet && (root.active || root.accentText) ? root.accent : root.foreground
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            font.weight: !root.quiet && root.active ? Font.DemiBold : Font.Normal
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.RightButton)
                root.rightClicked();
            else
                root.middleClicked();
        }
        onWheel: event => {
            if (root.symbol === "audio" || root.symbol === "muted" || root.symbol === "headphones" || root.symbol === "media" || root.symbol === "screen") {
                root.scrolled(event.angleDelta.y);
                event.accepted = true;
            } else
                event.accepted = false;
        }
    }
}
