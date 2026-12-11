import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import ".."

// Right drawer: power profile, battery state and the session actions that
// should always be one gesture away.
Item {
    id: root

    property var ui
    property var settings
    property var stats: null
    property string pending: ""
    property real confirmProgress: 0
    property string error: ""
    property bool canHibernate: false
    readonly property bool drawerActive: !!ui && ui.drawer === "power"
    property string batteryHealth: ""
    property string batteryCycles: ""
    property string batteryDesign: ""

    readonly property var battery: UPower.displayDevice
    readonly property bool batteryReady: !!(battery && battery.ready && battery.isPresent)
    readonly property int batteryPct: batteryReady ? Math.round(battery.percentage * 100) : 0
    readonly property bool batteryCharging: batteryReady && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged)
    readonly property color batteryTint: batteryCharging ? Theme.green : batteryPct <= 15 ? Theme.red : batteryPct <= 30 ? Theme.yellow : Theme.accent
    readonly property real batteryHealthValue: {
        const value = parseFloat(batteryHealth);
        return isFinite(value) ? value : 0;
    }
    readonly property color batteryHealthTint: batteryHealthValue >= 80 ? Theme.green : batteryHealthValue >= 60 ? Theme.yellow : Theme.red
    readonly property string batteryState: !batteryReady ? "Battery unavailable" : battery.state === UPowerDeviceState.FullyCharged ? "Fully charged" : battery.state === UPowerDeviceState.Charging ? "Charging" : UPower.onBattery ? "On battery" : "Plugged in"
    readonly property string batteryTime: {
        if (!batteryReady)
            return "";
        const seconds = batteryCharging ? battery.timeToFull : battery.timeToEmpty;
        if (!seconds || seconds <= 0)
            return "";
        const h = Math.floor(seconds / 3600), m = Math.floor(seconds % 3600 / 60);
        return (h ? h + "h " : "") + m + "m " + (batteryCharging ? "until full" : "remaining");
    }
    readonly property var sessionActions: {
        const list = [
            {
                id: "lock",
                label: "Lock",
                symbol: "lock",
                meta: "Lock the session",
                confirm: false,
                danger: false
            },
            {
                id: "sleep",
                label: "Sleep",
                symbol: "sleep",
                meta: "Suspend and lock",
                confirm: false,
                danger: false
            },
            {
                id: "screenoff",
                label: "Screen off",
                symbol: "screen",
                meta: "Display only",
                confirm: false,
                danger: false
            }
        ];
        if (canHibernate)
            list.push({
                id: "hibernate",
                label: "Hibernate",
                symbol: "sleep",
                meta: "Suspend to disk",
                confirm: true,
                danger: false
            });
        return list;
    }
    readonly property var powerActions: [
        {
            id: "logout",
            label: "Log out",
            symbol: "logout",
            meta: "Close the session",
            confirm: true,
            danger: false
        },
        {
            id: "reboot",
            label: "Restart",
            symbol: "restart",
            meta: "Reboot the computer",
            confirm: true,
            danger: false
        },
        {
            id: "shutdown",
            label: "Shut down",
            symbol: "power",
            meta: "Power off",
            confirm: true,
            danger: true
        }
    ]

    function parseBatteryInfo(raw) {
        const out = {};
        String(raw || "").split("\n").forEach(line => {
            const m = line.match(/^\s*([\w-]+):\s*(.+)$/);
            if (m)
                out[m[1]] = m[2].trim();
        });
        if (out["capacity"]) {
            const health = parseFloat(out["capacity"]);
            batteryHealth = isFinite(health) ? Math.round(health) + "%" : out["capacity"];
        }
        if (out["charge-cycles"])
            batteryCycles = out["charge-cycles"];
        if (out["energy-full-design"]) {
            const design = parseFloat(out["energy-full-design"]);
            batteryDesign = isFinite(design) ? Math.round(design) + " Wh" : out["energy-full-design"];
        }
    }
    function refreshBattery() {
        if (batteryInfo.running)
            return;
        batteryHealth = "";
        batteryCycles = "";
        batteryDesign = "";
        batteryInfo.running = true;
    }
    function minutes(value, zeroLabel) {
        const n = Number(value);
        return n > 0 ? Math.round(n) + "m" : (zeroLabel || "never");
    }
    Process {
        id: batteryInfo
        running: false
        command: ["/bin/sh", "-c", "upower -i \"$(upower -e | grep -i BAT | head -1)\""]
        stdout: StdioCollector {
            onStreamFinished: root.parseBatteryInfo(text)
        }
    }
    Process {
        id: hibernateProbe
        command: ["/bin/sh", "-c", "grep -qw disk /sys/power/state 2>/dev/null && echo yes || echo no"]
        stdout: StdioCollector {
            onStreamFinished: root.canHibernate = text.trim() === "yes"
        }
        Component.onCompleted: running = true
    }
    onDrawerActiveChanged: if (drawerActive && !batteryInfo.running && batteryHealth === "")
        batteryInfo.running = true
    Component.onCompleted: if (drawerActive)
        batteryInfo.running = true

    function actionTitle(id) {
        return ({
                logout: "Log out",
                reboot: "Restart",
                shutdown: "Shut down",
                hibernate: "Hibernate"
            })[id] || id;
    }
    function trigger(action) {
        if (runner.running)
            return;
        if (action.confirm && root.pending !== action.id) {
            root.pending = action.id;
            confirmTimer.restart();
            return;
        }
        root.run(action.id);
    }
    function run(action) {
        const commands = {
            lock: [Paths.helper("rice-lock"), "lock"],
            suspend: [Paths.helper("rice-lock"), "suspend"],
            screenoff: [Paths.helper("rice-dpms"), "off"],
            hibernate: ["systemctl", "hibernate"],
            logout: ["hyprctl", "dispatch", "hl.dsp.exit()"],
            reboot: ["systemctl", "reboot"],
            shutdown: ["systemctl", "poweroff"]
        };
        if (!commands[action] || runner.running)
            return;
        root.pending = "";
        root.error = "";
        runner.command = commands[action];
        runner.running = true;
    }
    Process {
        id: runner
        onExited: (code, status) => {
            if (code === 0)
                root.ui.closeDrawer();
            else
                root.error = "The action could not finish. Check permissions and try again.";
        }
    }
    Timer {
        id: confirmTimer
        interval: 5000
        onTriggered: root.pending = ""
    }
    Timer {
        id: confirmTick
        interval: 50
        repeat: true
        onTriggered: root.confirmProgress = Math.min(1, root.confirmProgress + 0.01)
    }
    onPendingChanged: {
        root.confirmProgress = 0;
        if (pending.length > 0)
            confirmTick.restart();
        else
            confirmTick.stop();
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 18
        clip: true
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        Column {
            id: body
            width: parent.width
            spacing: 13

            DrawerHeader {
                width: parent.width
                label: "POWER & SESSION"
                ui: root.ui
            }

            // Battery summary ------------------------------------------------
            Rectangle {
                width: parent.width
                height: 84
                radius: Theme.smallRadius
                color: Theme.ink(0.045)
                border.width: 1
                border.color: Theme.hairline
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 3
                    radius: 1.5
                    color: root.batteryTint
                }
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        text: root.batteryReady ? root.batteryPct + "%" : "—"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeDisplayLarge
                        font.bold: true
                    }
                    Text {
                        text: root.batteryState
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pixelSize: Theme.typeSmall
                    }
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.batteryCharging ? "charging" : "battery"
                    width: 22
                    height: 22
                    color: root.batteryTint
                    level: root.batteryReady ? root.batteryPct / 100 : 0
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 46
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.batteryTime
                    color: Theme.faint
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeCaption
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 15
                    anchors.right: parent.right
                    anchors.rightMargin: 15
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 9
                    height: 3
                    radius: 1.5
                    color: Theme.ink(0.12)
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.batteryPct / 100))
                        height: parent.height
                        radius: 1.5
                        color: root.batteryTint
                    }
                }
            }

            // Power profile --------------------------------------------------
            SectionHeader {
                text: "Power mode"
            }
            Row {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [
                        {
                            label: "Performance",
                            profile: PowerProfile.Performance
                        },
                        {
                            label: "Balanced",
                            profile: PowerProfile.Balanced
                        },
                        {
                            label: "Power saver",
                            profile: PowerProfile.PowerSaver
                        }
                    ]
                    ActionButton {
                        required property var modelData
                        width: (parent.width - 12) / 3
                        text: modelData.label
                        primary: PowerProfiles.profile === modelData.profile
                        enabled: modelData.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
                        onClicked: PowerProfiles.profile = modelData.profile
                    }
                }
            }
            SettingToggle {
                visible: !!root.settings
                width: parent.width
                label: "Power saver automatically at 15%"
                value: root.settings ? root.settings.data.power_auto_low_battery : false
                onChanged: value => {
                    if (root.settings)
                        root.settings.change("power_auto_low_battery", value);
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hairline
            }

            // Session actions ------------------------------------------------
            SectionHeader {
                text: "Session"
            }
            Grid {
                id: sessionGrid
                width: parent.width
                columns: 2
                spacing: 7
                Repeater {
                    model: root.sessionActions
                    DrawerTile {
                        required property var modelData
                        width: (sessionGrid.width - sessionGrid.spacing) / 2
                        symbol: modelData.symbol
                        label: root.pending === modelData.id ? (modelData.label + "?") : modelData.label
                        meta: root.pending === modelData.id ? "Press again to confirm" : modelData.meta
                        active: root.pending === modelData.id
                        danger: modelData.danger || root.pending === modelData.id
                        progress: root.pending === modelData.id ? root.confirmProgress : -1
                        enabled: !runner.running
                        onClicked: root.trigger(modelData)
                    }
                }
            }

            SectionHeader {
                text: "Power"
            }
            Grid {
                id: powerGrid
                width: parent.width
                columns: 2
                spacing: 7
                Repeater {
                    model: root.powerActions
                    DrawerTile {
                        required property var modelData
                        width: (powerGrid.width - powerGrid.spacing) / 2
                        symbol: modelData.symbol
                        label: root.pending === modelData.id ? (modelData.label + "?") : modelData.label
                        meta: root.pending === modelData.id ? "Press again to confirm" : modelData.meta
                        active: root.pending === modelData.id
                        danger: modelData.danger || root.pending === modelData.id
                        progress: root.pending === modelData.id ? root.confirmProgress : -1
                        enabled: !runner.running
                        onClicked: root.trigger(modelData)
                    }
                }
            }
            Text {
                visible: root.pending.length > 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Press " + root.actionTitle(root.pending) + " again to confirm. The confirmation clears after a few seconds."
                color: Theme.yellow
                font.family: Theme.font
                font.pixelSize: Theme.typeSmall
            }
            Text {
                visible: runner.running
                text: "Working…"
                color: Theme.subtext
                font.family: Theme.font
                font.pixelSize: Theme.typeCompact
            }
            Text {
                visible: root.error.length > 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.error
                color: Theme.red
                font.family: Theme.font
                font.pixelSize: Theme.typeCompact
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hairline
            }
            Row {
                width: parent.width
                SectionHeader {
                    text: "Battery health"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item {
                    width: Math.max(0, parent.width - 150)
                    height: 1
                }
                ActionButton {
                    symbol: "restart"
                    tooltip: "Refresh battery data"
                    enabled: !batteryInfo.running
                    onClicked: root.refreshBattery()
                }
            }
            Row {
                width: parent.width
                spacing: 22
                Column {
                    spacing: 2
                    SectionLabel {
                        text: "HEALTH"
                    }
                    Text {
                        text: root.batteryHealth || "—"
                        color: root.batteryHealth ? root.batteryHealthTint : Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
                Column {
                    spacing: 2
                    SectionLabel {
                        text: "CYCLES"
                    }
                    Text {
                        text: root.batteryCycles || "—"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
                Column {
                    spacing: 2
                    SectionLabel {
                        text: "DESIGN"
                    }
                    Text {
                        text: root.batteryDesign || "—"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
            }
            Rectangle {
                visible: root.batteryHealth.length > 0
                width: parent.width
                height: 3
                radius: 1.5
                color: Theme.ink(0.12)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, root.batteryHealthValue / 100))
                    height: parent.height
                    radius: 1.5
                    color: root.batteryHealthTint
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hairline
            }
            SectionHeader {
                text: "System"
            }
            Row {
                width: parent.width
                spacing: 12
                Meter {
                    width: (parent.width - 24) / 3
                    label: "CPU"
                    value: root.stats && root.stats.values.cpu !== null ? Math.round(root.stats.values.cpu) + "%" : "—"
                    fraction: root.stats && root.stats.values.cpu !== null ? root.stats.values.cpu / 100 : 0
                    tint: root.stats && root.stats.values.cpu > 85 ? Theme.red : root.stats && root.stats.values.cpu > 65 ? Theme.yellow : Theme.accent
                }
                Meter {
                    width: (parent.width - 24) / 3
                    label: "RAM"
                    value: root.stats && root.stats.values.memoryUsed !== undefined ? root.stats.values.memoryUsed + "/" + root.stats.values.memoryTotal : "—"
                    fraction: root.stats && root.stats.values.memoryTotal > 0 ? root.stats.values.memoryUsed / root.stats.values.memoryTotal : 0
                    tint: root.stats && root.stats.values.memoryTotal > 0 && root.stats.values.memoryUsed / root.stats.values.memoryTotal > 0.9 ? Theme.red : Theme.accent
                }
                Meter {
                    width: (parent.width - 24) / 3
                    label: "TEMP"
                    value: root.stats && root.stats.values.temperature !== null ? root.stats.values.temperature + "°" : "—"
                    fraction: root.stats && root.stats.values.temperature !== null ? Math.max(0, Math.min(1, (root.stats.values.temperature - 20) / 80)) : 0
                    tint: root.stats && root.stats.values.temperature > 85 ? Theme.red : root.stats && root.stats.values.temperature > 70 ? Theme.yellow : Theme.green
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hairline
            }

            MenuRow {
                visible: !!root.settings
                width: parent.width
                text: "Lock & sleep timers"
                subtext: root.settings ? "Lock " + root.minutes(root.settings.data.lock_minutes) + " · display off " + root.minutes(root.settings.data.dpms_minutes) + " · suspend " + root.minutes(root.settings.data.suspend_minutes) : ""
                trailing: "›"
                symbol: "lock"
                onClicked: root.ui.openSystem("lock")
            }

            Row {
                spacing: 7
                ActionButton {
                    text: "Power settings…"
                    symbol: "settings"
                    onClicked: root.ui.openSystem("power")
                }
                ActionButton {
                    text: "Lock & sleep…"
                    symbol: "lock"
                    onClicked: root.ui.openSystem("lock")
                }
            }
        }
    }
}
