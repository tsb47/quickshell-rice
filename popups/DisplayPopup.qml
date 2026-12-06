import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Card {
    id: root
    property var ui
    property real textScale: 1
    implicitHeight: body.implicitHeight + pad * 2

    Process {
        id: scaleRead
        command: ["gsettings", "get", "org.gnome.desktop.interface", "text-scaling-factor"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = parseFloat(String(text).trim());
                if (isFinite(value))
                    root.textScale = value;
            }
        }
    }
    Process {
        id: scaleWrite
    }
    Timer {
        id: scaleDebounce
        interval: 180
        onTriggered: {
            if (scaleWrite.running)
                return;
            scaleWrite.command = ["gsettings", "set", "org.gnome.desktop.interface", "text-scaling-factor", String(root.textScale)];
            scaleWrite.running = true;
        }
    }
    Component.onCompleted: if (!scaleRead.running)
        scaleRead.running = true

    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 12

        DialogHeader {
            width: parent.width
            symbol: "screen"
            title: "Display"
            meta: Quickshell.screens.length + " screen" + (Quickshell.screens.length === 1 ? "" : "s") + " · brightness and scaling"
        }

        BrightnessControl {
            width: parent.width
            showTitle: false
        }

        Divider {}

        SectionHeader {
            text: "Text size"
        }
        SettingSlider {
            width: parent.width
            label: "Interface text scale"
            from: 80
            to: 150
            step: 5
            unit: "%"
            value: root.textScale * 100
            onChanged: value => {
                root.textScale = value / 100;
                scaleDebounce.restart();
            }
        }

        Divider {}

        SectionHeader {
            text: "Screens"
        }
        Repeater {
            model: Quickshell.screens
            MenuRow {
                required property var modelData
                width: parent.width
                text: modelData.name
                subtext: modelData.width + " × " + modelData.height
                symbol: "screen"
            }
        }
        ActionButton {
            text: "Screen setup…"
            symbol: "settings"
            onClicked: root.ui.settingsTo("display")
        }
    }
}
