import QtQuick
import "."

Item {
    id: root
    property string kind: "grip"
    property bool hovered: false
    property bool active: false
    property bool available: true
    implicitWidth: kind === "resize" ? 16 : 18
    implicitHeight: kind === "resize" ? 16 : 15
    scale: hovered && available && !active ? 1.06 : 1
    opacity: available ? (hovered || active ? 1 : 0.74) : 0.32
    Behavior on scale {
        NumberAnimation {
            duration: Motion.duration(90)
            easing.type: Easing.OutCubic
        }
    }
    Behavior on opacity {
        NumberAnimation {
            duration: Motion.duration(80)
        }
    }

    Rectangle {
        anchors.fill: body
        anchors.margins: -1
        radius: body.radius + 1
        color: "#50000000"
        opacity: root.hovered || root.active ? 0.55 : 0.32
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.duration(80)
            }
        }
    }
    Rectangle {
        id: body
        anchors.fill: parent
        radius: 5
        color: root.active ? Theme.accent : Qt.rgba(Theme.surfaceHi.r, Theme.surfaceHi.g, Theme.surfaceHi.b, 0.94)
        border.width: 1
        border.color: root.active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.95) : root.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55) : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
        Behavior on color {
            ColorAnimation {
                duration: Motion.duration(80)
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Motion.duration(80)
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.accent
            opacity: root.hovered && !root.active ? 0.10 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Motion.duration(80)
                }
            }
        }
        Column {
            visible: root.kind === "grip"
            anchors.centerIn: parent
            spacing: 1.6
            Repeater {
                model: 3
                Row {
                    spacing: 2
                    Repeater {
                        model: 2
                        Rectangle {
                            width: 1.7
                            height: 1.7
                            radius: 0.85
                            color: root.active ? Theme.bg : Theme.subtext
                        }
                    }
                }
            }
        }
        Icon {
            visible: root.kind === "settings"
            anchors.centerIn: parent
            name: "settings"
            width: 10
            height: 10
            color: root.active ? Theme.bg : Theme.text
        }
        Icon {
            visible: root.kind === "grid"
            anchors.centerIn: parent
            name: "workspaces"
            width: 10
            height: 10
            color: root.active ? Theme.bg : Theme.text
        }
        Item {
            visible: root.kind === "resize"
            anchors.fill: parent
            Rectangle {
                width: 7
                height: 1.5
                radius: 0.75
                color: root.active ? Theme.bg : Theme.subtext
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 3
                anchors.bottomMargin: 3
            }
            Rectangle {
                width: 1.5
                height: 7
                radius: 0.75
                color: root.active ? Theme.bg : Theme.subtext
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 3
                anchors.bottomMargin: 3
            }
            Rectangle {
                width: 3.5
                height: 1.5
                radius: 0.75
                color: root.active ? Theme.bg : Theme.subtext
                opacity: 0.55
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 6
                anchors.bottomMargin: 6
            }
            Rectangle {
                width: 1.5
                height: 3.5
                radius: 0.75
                color: root.active ? Theme.bg : Theme.subtext
                opacity: 0.55
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 6
                anchors.bottomMargin: 6
            }
        }
    }
}
