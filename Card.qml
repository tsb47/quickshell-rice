import QtQuick
import "."

Rectangle {
    id: root

    property int pad: 14
    readonly property color hairline: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
    readonly property color raised: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.05)

    radius: Math.min(Theme.radius, 12)
    // Frosted glass: translucent enough to feel part of the wallpaper, with a
    // soft inner light so text keeps its edge.
    color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, Theme.isLight ? Math.min(0.98, Theme.panelAlpha + 0.08) : Theme.panelAlpha)
    border.width: 1
    border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, Theme.isLight ? 0.18 : 0.16)
    antialiasing: true
    clip: false

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(1, 1, 1, Theme.isLight ? 0.22 : 0.055) }
            GradientStop { position: 0.38; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, Theme.isLight ? 0.015 : 0.10) }
        }
    }

    implicitWidth: 320
    implicitHeight: 200
}
