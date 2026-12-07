import QtQuick
import Quickshell
import Quickshell.Wayland
import "."

PanelWindow {
    id: root
    property int value: 0
    property bool muted: false
    function reveal() {
        lifetime.restart();
    }
    visible: lifetime.running || panel.opacity > 0
    anchors {
        bottom: true
    }
    margins.bottom: 72
    implicitWidth: 240
    implicitHeight: 68
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-volume"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    Timer {
        id: lifetime
        interval: 1100
    }
    Rectangle {
        id: panel
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.panel
        border.width: 1
        border.color: Theme.border
        opacity: lifetime.running ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 100
            }
        }
        Icon {
            x: 16
            y: 15
            name: root.muted ? "muted" : "audio"
            color: Theme.accent
        }
        Text {
            x: 44
            y: 14
            text: root.muted ? "Output muted" : "Volume"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeBody
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: 14
            text: root.value + "%"
            color: Theme.subtext
            font.family: Theme.mono
            font.pixelSize: Theme.typeBody
        }
        Rectangle {
            x: 16
            y: 45
            width: parent.width - 32
            height: 5
            radius: 3
            color: Theme.border
            Rectangle {
                width: parent.width * Math.min(1, root.value / 100)
                height: parent.height
                radius: 3
                color: root.muted ? Theme.faint : Theme.accent
            }
        }
    }
}
