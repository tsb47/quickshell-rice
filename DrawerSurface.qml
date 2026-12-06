import QtQuick
import "."

// Glass sheet shared by every edge drawer. Corners are rounded only on the
// inward side so the sheet reads as something sliding out of the screen edge.
Rectangle {
    id: root

    property string edge: "right"   // left | right | bottom
    property int cornerRadius: Theme.radius

    readonly property bool atBottom: edge === "bottom"
    readonly property bool atLeft: edge === "left"
    readonly property bool atRight: edge === "right"

    radius: 0
    topLeftRadius: atBottom || atRight ? cornerRadius : 0
    topRightRadius: atBottom || atLeft ? cornerRadius : 0
    bottomLeftRadius: atRight ? cornerRadius : 0
    bottomRightRadius: atLeft ? cornerRadius : 0

    color: Theme.surfaceFill(Theme.isLight ? Math.min(0.97, Theme.panelAlpha + 0.12) : Theme.panelAlpha)
    border.width: 1
    border.color: Theme.ink(Theme.isLight ? 0.20 : 0.16)
    antialiasing: true
    clip: true

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(1, 1, 1, Theme.isLight ? 0.20 : 0.07)
            }
            GradientStop {
                position: 0.30
                color: "transparent"
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, Theme.isLight ? 0.02 : 0.12)
            }
        }
    }

    // A hairline of accent on the side facing the desktop anchors the sheet.
    Rectangle {
        width: root.atBottom ? parent.width : 1
        height: root.atBottom ? 1 : parent.height
        x: root.atLeft ? parent.width - width : 0
        y: 0
        color: Theme.accentFill(0.22)
    }
}
