import QtQuick
import Quickshell.Services.UPower
import ".."

Card {
    id: root
    property var device
    property var ui
    property bool detailsOpen: true
    readonly property bool ready: !!(device && device.ready && device.isPresent)
    readonly property int pct: ready ? Math.round(device.percentage * 100) : 0
    readonly property bool charging: ready && device.state === UPowerDeviceState.Charging
    implicitHeight: body.implicitHeight + pad * 2
    function timeText(seconds) {
        if (!seconds || seconds <= 0)
            return "Estimating remaining time…";
        const h = Math.floor(seconds / 3600);
        const m = Math.floor(seconds % 3600 / 60);
        return "About " + (h ? h + "h " : "") + m + "m " + (charging ? "until full" : "remaining");
    }
    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 12
        DialogHeader {
            width: parent.width
            symbol: "battery"
            title: "Battery"
            meta: !root.ready ? "Unavailable" : root.device.state === UPowerDeviceState.FullyCharged ? "Fully charged" : root.charging ? "Charging" : UPower.onBattery ? "On battery" : "Plugged in"
            detail: root.ready ? root.pct + "%" : ""
        }
        Text {
            text: root.ready ? root.pct + "%" : "—"
            font.family: Theme.mono
            font.pixelSize: Theme.typeDisplay
            color: root.ready && root.pct <= 15 && !root.charging ? Theme.red : Theme.text
        }
        Rectangle {
            width: parent.width
            height: 7
            radius: 4
            color: Theme.surfaceHi
            Rectangle {
                width: parent.width * (root.ready ? root.device.percentage : 0)
                height: parent.height
                radius: 4
                color: root.charging ? Theme.green : Theme.accent
            }
        }
        Text {
            text: !root.ready ? "Battery status unavailable" : root.charging ? "Charging" : root.device.state === UPowerDeviceState.FullyCharged ? "Fully charged" : UPower.onBattery ? "On battery" : "Plugged in"
            font.family: Theme.font
            font.pixelSize: Theme.typeBody
            color: Theme.text
        }
        SectionLabel {
            visible: root.ready && root.device.state !== UPowerDeviceState.FullyCharged
            text: root.ready ? root.timeText(root.charging ? root.device.timeToFull : root.device.timeToEmpty) : ""
        }
        Choice {
            width: parent.width
            value: PowerProfiles.profile
            choices: [
                {
                    label: "Balanced",
                    value: PowerProfile.Balanced
                },
                {
                    label: "Power saver",
                    value: PowerProfile.PowerSaver
                }
            ].concat(PowerProfiles.hasPerformanceProfile ? [
                {
                    label: "Performance",
                    value: PowerProfile.Performance
                }
            ] : [])
            onChosen: value => PowerProfiles.profile = value
        }
        ActionButton {
            text: root.detailsOpen ? "Hide battery details" : "Battery details"
            onClicked: root.detailsOpen = !root.detailsOpen
        }
        SectionLabel {
            visible: root.detailsOpen && root.ready && root.device.healthSupported
            text: root.ready ? "Battery health · " + Math.round(root.device.healthPercentage) + "% of original capacity" : ""
        }
        ActionButton {
            text: "Power settings…"
            symbol: "settings"
            onClicked: root.ui.settingsTo("power")
        }
    }
}
