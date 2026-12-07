import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import ".."

Card {
    id: root
    property var ui
    property var settings: null
    property string pending: ""
    property string error: ""
    readonly property var battery: UPower.displayDevice
    readonly property bool batteryReady: !!(battery && battery.ready && battery.isPresent)
    readonly property int batteryPct: batteryReady ? Math.round(battery.percentage * 100) : 0
    readonly property bool batteryCharging: batteryReady && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged)
    readonly property string batteryState: !batteryReady ? "Unavailable" : battery.state === UPowerDeviceState.FullyCharged ? "Fully charged" : battery.state === UPowerDeviceState.Charging ? "Charging" : UPower.onBattery ? "On battery" : "Plugged in"
    readonly property string batteryTime: {
        if (!batteryReady)
            return "";
        const seconds = batteryCharging ? battery.timeToFull : battery.timeToEmpty;
        if (!seconds || seconds <= 0)
            return "";
        const h = Math.floor(seconds / 3600), m = Math.floor(seconds % 3600 / 60);
        return (h ? h + "h " : "") + m + "m " + (batteryCharging ? "until full" : "remaining");
    }
    property string batteryHealth: ""
    property string batteryCycles: ""
    property string batteryDesign: ""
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
    Process {
        id: batteryInfo
        running: true
        command: ["/bin/sh", "-c", "upower -i $(upower -e | grep -i BAT | head -1)"]
        stdout: StdioCollector {
            onStreamFinished: root.parseBatteryInfo(text)
        }
    }

    implicitHeight: body.implicitHeight + pad * 2
    function title(action) {
        return ({
                logout: "Log out",
                reboot: "Restart",
                shutdown: "Shut down"
            })[action] || action;
    }
    function run(action) {
        const commands = {
            lock: [Paths.helper("rice-lock"), "lock"],
            suspend: [Paths.helper("rice-lock"), "suspend"],
            logout: ["hyprctl", "dispatch", "hl.dsp.exit()"],
            reboot: ["systemctl", "reboot"],
            shutdown: ["systemctl", "poweroff"]
        };
        if (!commands[action] || runner.running)
            return;
        error = "";
        runner.command = commands[action];
        runner.running = true;
    }
    Process {
        id: runner
        onExited: (code, status) => {
            if (code === 0)
                root.ui.close();
            else
                root.error = "The action could not finish. Check permissions and try again.";
        }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: root.pad
        clip: true
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        Column {
            id: body
            width: parent.width
            spacing: 12
            DialogHeader {
                width: parent.width
                symbol: "power"
                title: root.pending ? root.title(root.pending) + "?" : "Power & session"
            }
            Column {
                width: parent.width
                visible: root.pending.length === 0
                spacing: 12
                SectionHeader {
                    text: "Battery"
                }
                Row {
                    width: parent.width
                    spacing: 18
                    Column {
                        spacing: 2
                        Text {
                            text: root.batteryReady ? root.batteryPct + "%" : "—"
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeHero
                            font.bold: true
                        }
                        Text {
                            text: root.batteryState
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCompact
                        }
                    }
                    Column {
                        spacing: 2
                        Text {
                            text: "TIME"
                            color: Theme.faint
                            font.family: Theme.font
                            font.pixelSize: Theme.typeMicro
                            font.letterSpacing: 1
                        }
                        Text {
                            text: root.batteryTime || "—"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCompact
                        }
                    }
                    Column {
                        visible: root.batteryHealth !== ""
                        spacing: 2
                        Text {
                            text: "HEALTH"
                            color: Theme.faint
                            font.family: Theme.font
                            font.pixelSize: Theme.typeMicro
                            font.letterSpacing: 1
                        }
                        Text {
                            text: root.batteryHealth
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCompact
                        }
                    }
                    Column {
                        visible: root.batteryCycles !== ""
                        spacing: 2
                        Text {
                            text: "CYCLES"
                            color: Theme.faint
                            font.family: Theme.font
                            font.pixelSize: Theme.typeMicro
                            font.letterSpacing: 1
                        }
                        Text {
                            text: root.batteryCycles
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCompact
                        }
                    }
                    Column {
                        visible: root.batteryDesign !== ""
                        spacing: 2
                        Text {
                            text: "DESIGN"
                            color: Theme.faint
                            font.family: Theme.font
                            font.pixelSize: Theme.typeMicro
                            font.letterSpacing: 1
                        }
                        Text {
                            text: root.batteryDesign
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCompact
                        }
                    }
                }
                Divider {}
                SectionHeader {
                    text: "Power mode"
                }
                SettingToggle {
                    visible: !!root.settings
                    width: parent.width
                    label: "Automatic power saver at 15%"
                    value: root.settings ? root.settings.data.power_auto_low_battery : false
                    onChanged: value => root.settings.change("power_auto_low_battery", value)
                }
                Row {
                    width: parent.width
                    spacing: 4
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
                            width: (parent.width - 8) / 3
                            text: modelData.label
                            primary: PowerProfiles.profile === modelData.profile
                            enabled: modelData.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile
                            onClicked: PowerProfiles.profile = modelData.profile
                        }
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.border
                }
                Row {
                    spacing: 8
                    ActionButton {
                        text: "Lock"
                        symbol: "lock"
                        enabled: !runner.running
                        onClicked: root.run("lock")
                    }
                    ActionButton {
                        text: "Sleep"
                        symbol: "sleep"
                        enabled: !runner.running
                        onClicked: root.run("suspend")
                    }
                }
                MenuRow {
                    width: parent.width
                    text: "Log out"
                    symbol: "logout"
                    trailing: "›"
                    onClicked: root.pending = "logout"
                }
                MenuRow {
                    width: parent.width
                    text: "Restart"
                    symbol: "restart"
                    trailing: "›"
                    onClicked: root.pending = "reboot"
                }
                MenuRow {
                    width: parent.width
                    text: "Shut down"
                    symbol: "power"
                    trailing: "›"
                    onClicked: root.pending = "shutdown"
                }
            }
            Row {
                visible: root.pending.length > 0
                spacing: 8
                ActionButton {
                    text: "Cancel"
                    enabled: !runner.running
                    onClicked: root.pending = ""
                }
                ActionButton {
                    text: runner.running ? "Working…" : root.title(root.pending)
                    danger: true
                    primary: true
                    enabled: !runner.running
                    onClicked: root.run(root.pending)
                }
            }
            Text {
                visible: root.error.length > 0
                text: root.error
                width: parent.width
                wrapMode: Text.WordWrap
                color: Theme.red
                font.family: Theme.font
                font.pixelSize: Theme.typeBody
            }
        }
    }
}
