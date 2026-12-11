import QtQuick
import Quickshell
import ".."

Card {
    id: root
    property var stats
    implicitHeight: body.implicitHeight + pad * 2
    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 12
        DialogHeader {
            width: parent.width
            symbol: "system"
            title: "System monitor"
            meta: "Live · every " + (root.stats.interval || 3) + "s"
        }
        SectionHeader {
            text: "Resources"
        }
        SectionLabel {
            text: "CPU · " + (root.stats.values.cpu === null ? "Measuring…" : Math.round(root.stats.values.cpu) + "%")
        }
        SectionLabel {
            text: "Memory · " + root.stats.values.memoryUsed + " / " + root.stats.values.memoryTotal + " GiB"
        }
        SectionLabel {
            text: "Storage · " + (root.stats.values.diskUsed || 0) + " / " + (root.stats.values.diskTotal || 0) + " GiB"
        }
        SectionLabel {
            text: root.stats.values.temperature === null ? "Temperature unavailable" : "Temperature · " + root.stats.values.temperature + " °C"
        }
        SectionLabel {
            text: "Updates every " + root.stats.interval + " seconds while a monitor widget is in use."
            width: parent.width
            wrapMode: Text.WordWrap
        }
        ActionButton {
            text: "Open full system monitor"
            symbol: "system"
            onClicked: Quickshell.execDetached([Paths.helper("rice-terminal"), "--title", "System monitor", "-e", "btop"])
        }
    }
}
