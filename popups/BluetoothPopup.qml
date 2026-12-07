import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire
import ".."

Card {
    id: root
    property var ui
    property bool compact: false
    property bool savedOpen: true
    property bool nearbyOpen: true
    readonly property var connected: rows.filter(d => d.connected)
    readonly property var saved: rows.filter(d => d.paired && !d.connected)
    readonly property var nearby: rows.filter(d => !d.paired && !d.connected)
    readonly property var visibleDevices: connected.concat(savedOpen ? saved : [], nearbyOpen ? nearby : [])
    onNearbyOpenChanged: if (!nearbyOpen && adapter && ownsScan) {
        adapter.discovering = false;
        ownsScan = false;
        scanTimer.stop();
    }
    function deviceIcon(device) {
        const hint = String(device.icon || "").toLowerCase();
        return /headset|headphone/.test(hint) ? "headphones" : /audio|speaker/.test(hint) ? "audio" : /keyboard/.test(hint) ? "keyboard" : /mouse/.test(hint) ? "mouse" : /phone/.test(hint) ? "phone" : "bluetooth";
    }
    property var adapter: Bluetooth.defaultAdapter
    property var rows: []
    property var details: null
    property var pendingDevice: null
    property string pendingAction: ""
    property bool confirmForget: false
    property bool ownsScan: false
    property string error: ""
    property var pairing: ({})
    Process {
        id: agent
        running: Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        stdinEnabled: true
        command: ["python3", Paths.helper("rice-bluetooth-agent")]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const v = JSON.parse(line);
                    if (v.kind === "error")
                        root.error = v.message;
                    else if (v.kind !== "ready")
                        root.pairing = v;
                } catch (e) {}
            }
        }
    }
    function answer(accept) {
        agent.write(JSON.stringify({
            accept: accept,
            value: pin.text
        }) + "\n");
        pin.text = "";
    }
    implicitHeight: body.implicitHeight + pad * 2
    function refresh() {
        const devices = Bluetooth.devices ? Bluetooth.devices.values : [];
        const sorted = devices.slice().sort((a, b) => Number(b.connected) - Number(a.connected) || Number(b.paired) - Number(a.paired) || (a.name || a.address).localeCompare(b.name || b.address));
        rows = rows.length ? rows.filter(d => devices.indexOf(d) >= 0).concat(sorted.filter(d => rows.indexOf(d) < 0)) : sorted;
        if (details && devices.indexOf(details) < 0)
            details = null;
        if (pendingDevice && devices.indexOf(pendingDevice) < 0) {
            operation.stop();
            pendingDevice = null;
            pendingAction = "";
            pairing = ({});
            pairing = ({});
            error = "The device is no longer available. Scan and try again.";
        }
    }
    function scan() {
        if (!adapter || !adapter.enabled)
            return;
        error = "";
        if (!adapter.discovering) {
            adapter.discovering = true;
            ownsScan = true;
        }
        scanTimer.restart();
    }
    function toggle(device) {
        if (!device || pendingDevice || !adapter || !adapter.enabled)
            return;
        error = "";
        pendingDevice = device;
        pendingAction = device.connected ? "disconnect" : device.paired ? "connect" : "pair";
        operation.restart();
        if (pendingAction === "disconnect")
            device.disconnect();
        else if (pendingAction === "connect")
            device.connect();
        else
            device.pair();
    }
    function finishIfReady() {
        if (!pendingDevice)
            return;
        if (pendingAction === "pair" && pendingDevice.paired && !pendingDevice.connected) {
            pendingAction = "connect";
            pairing = ({});
            operation.restart();
            pendingDevice.connect();
            return;
        }
        if ((pendingAction === "connect" && pendingDevice.connected) || (pendingAction === "disconnect" && !pendingDevice.connected) || (pendingAction === "pair" && pendingDevice.paired)) {
            operation.stop();
            pendingDevice = null;
            pendingAction = "";
            pairing = ({});
        }
    }
    function status(device) {
        if (device === pendingDevice)
            return pendingAction === "connect" ? "Connecting…" : pendingAction === "disconnect" ? "Disconnecting…" : "Pairing…";
        if (device.connected) {
            const output = Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.name.toLowerCase().replace(/_/g, ":").indexOf(String(device.address).toLowerCase()) >= 0;
            return (compact ? (output ? "Audio output" : "Connected") : "Connected" + (output ? " · Audio output" : "")) + (device.batteryAvailable ? " · " + Math.round(device.battery * 100) + (compact ? "%" : "% battery") : "");
        }
        return device.paired ? "Saved device" : "Nearby · Not paired";
    }
    Component.onCompleted: {
        refresh();
        if (compact)
            scan();
    }
    Component.onDestruction: if (adapter && ownsScan)
        adapter.discovering = false
    Connections {
        target: Bluetooth.devices
        function onValuesChanged() {
            root.refresh();
        }
    }
    Connections {
        target: root.pendingDevice
        ignoreUnknownSignals: true
        function onConnectedChanged() {
            root.finishIfReady();
        }
        function onPairedChanged() {
            root.finishIfReady();
        }
    }
    Timer {
        id: scanTimer
        interval: 12000
        onTriggered: {
            if (root.adapter && root.ownsScan)
                root.adapter.discovering = false;
            root.ownsScan = false;
            root.refresh();
        }
    }
    Timer {
        id: operation
        interval: 25000
        onTriggered: {
            root.error = root.pendingAction === "pair" ? "Pairing was not completed. Check the device's pairing mode and any confirmation prompt." : "Could not confirm the connection. Make sure the device is awake and nearby.";
            root.pendingDevice = null;
            root.pendingAction = "";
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
            spacing: 10
            Row {
                width: parent.width
                DialogHeader {
                    width: parent.width - 52
                    symbol: "bluetooth"
                    title: "Bluetooth"
                    meta: !root.adapter ? "No adapter" : root.adapter.enabled ? root.connected.length + " connected" : "Off"
                    detail: root.adapter && root.adapter.enabled ? "On" : ""
                }
                Toggle {
                    checked: !!root.adapter && root.adapter.enabled
                    enabled: !!root.adapter && !root.pendingDevice
                    label: "Bluetooth enabled"
                    onToggled: root.adapter.enabled = !root.adapter.enabled
                }
            }
            BodyText {
                text: !root.adapter ? "No Bluetooth adapter available" : root.adapter.enabled ? "Connect headphones, keyboards, and more." : "Bluetooth is off"
                width: parent.width
                wrapMode: Text.WordWrap
            }
            Row {
                width: parent.width
                spacing: 8
                ActionButton {
                    visible: root.compact
                    text: scanTimer.running ? "Scanning…" : "Scan again"
                    enabled: !!root.adapter && root.adapter.enabled && !scanTimer.running
                    onClicked: root.scan()
                }
                ActionButton {
                    visible: !root.compact
                    text: root.savedOpen ? "Hide saved devices" : "Saved devices (" + root.saved.length + ")"
                    onClicked: root.savedOpen = !root.savedOpen
                }
                ActionButton {
                    visible: !root.compact
                    text: root.nearbyOpen ? "Hide nearby devices" : "Nearby devices…"
                    enabled: !!root.adapter && root.adapter.enabled
                    onClicked: {
                        root.nearbyOpen = !root.nearbyOpen;
                        if (root.nearbyOpen)
                            root.scan();
                    }
                }
                ActionButton {
                    visible: !root.compact && root.nearbyOpen
                    text: scanTimer.running ? "Scanning…" : "Scan again"
                    enabled: !scanTimer.running
                    onClicked: root.scan()
                }
            }
            Column {
                width: parent.width
                spacing: 8
                visible: !!root.pairing.kind
                SectionLabel {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: root.pairing.kind === "display" ? "Enter this code on the device: " + root.pairing.code : root.pairing.kind === "confirm" ? "Does this code match the device? " + root.pairing.code : "Bluetooth pairing · " + (root.pairing.kind === "authorize" ? "Allow this device?" : "Enter the device PIN / passkey")
                }
                Field {
                    id: pin
                    visible: root.pairing.kind === "pin" || root.pairing.kind === "passkey"
                    Accessible.name: "Bluetooth pairing code"
                    onAccepted: root.answer(true)
                }
                Row {
                    spacing: 8
                    ActionButton {
                        text: "Confirm"
                        visible: root.pairing.kind !== "display"
                        onClicked: root.answer(true)
                    }
                    ActionButton {
                        text: "Reject"
                        visible: root.pairing.kind !== "display"
                        onClicked: root.answer(false)
                    }
                }
            }
            ListView {
                width: parent.width
                height: contentHeight
                clip: true
                model: root.visibleDevices
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                delegate: Column {
                    id: deviceRow
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    readonly property bool first: index === 0 || !root.visibleDevices[index - 1] || modelData.connected !== root.visibleDevices[index - 1].connected || modelData.paired !== root.visibleDevices[index - 1].paired
                    spacing: 4
                    SectionHeader {
                        visible: deviceRow.first
                        text: deviceRow.modelData.connected ? "Connected" : deviceRow.modelData.paired ? "Saved" : "Nearby"
                    }
                    Row {
                        width: parent.width
                        height: 54
                        spacing: 6
                        MenuRow {
                            width: parent.width - action.width - 6
                            text: deviceRow.modelData.name || deviceRow.modelData.address
                            subtext: root.status(deviceRow.modelData)
                            symbol: root.deviceIcon(deviceRow.modelData)
                            active: deviceRow.modelData.connected
                            onClicked: {
                                root.details = deviceRow.modelData;
                                root.confirmForget = false;
                            }
                        }
                        ActionButton {
                            id: action
                            anchors.verticalCenter: parent.verticalCenter
                            text: deviceRow.modelData === root.pendingDevice ? "Working…" : deviceRow.modelData.connected ? "Disconnect" : deviceRow.modelData.paired ? "Connect" : "Pair & connect"
                            enabled: !root.pendingDevice && !!root.adapter && root.adapter.enabled
                            onClicked: {
                                if (!deviceRow.modelData.paired)
                                    root.details = deviceRow.modelData;
                                root.toggle(deviceRow.modelData);
                            }
                        }
                    }
                }
            }
            SectionLabel {
                visible: root.visibleDevices.length === 0
                text: scanTimer.running ? "Looking for devices…" : "No connected devices. Open Saved or Nearby to connect."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            Column {
                width: parent.width
                visible: !!root.details
                spacing: 10
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.border
                }
                Text {
                    text: root.details ? (root.confirmForget ? "Forget " : "") + (root.details.name || root.details.address) + (root.confirmForget ? "?" : "") : ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLabel
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
                SectionLabel {
                    text: root.confirmForget ? "You will need to pair this device again." : root.details ? root.status(root.details) : ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
                Row {
                    visible: !!root.details && !root.confirmForget
                    width: parent.width
                    spacing: 8
                    Field {
                        id: alias
                        width: parent.width - 100
                        text: root.details ? root.details.name : ""
                        placeholderText: "Device name"
                        Accessible.name: "Device name"
                    }
                    ActionButton {
                        text: "Rename"
                        enabled: alias.text.trim().length > 0 && !root.pendingDevice
                        onClicked: root.details.name = alias.text.trim()
                    }
                }
                SettingToggle {
                    visible: !!root.details && root.details.paired && !root.confirmForget
                    width: parent.width
                    label: "Trust this device"
                    value: root.details ? root.details.trusted : false
                    onChanged: value => root.details.trusted = value
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    ActionButton {
                        visible: !root.confirmForget
                        text: root.details && root.details.connected ? "Disconnect" : root.details && root.details.paired ? "Connect" : "Pair & connect"
                        enabled: !root.pendingDevice && !!root.adapter && root.adapter.enabled
                        onClicked: root.toggle(root.details)
                    }
                    ActionButton {
                        visible: !!root.details && root.details.paired
                        text: root.confirmForget ? "Forget device" : "Forget…"
                        danger: root.confirmForget
                        primary: root.confirmForget
                        enabled: !root.pendingDevice && !!root.adapter && root.adapter.enabled
                        onClicked: {
                            if (!root.confirmForget)
                                root.confirmForget = true;
                            else {
                                root.details.forget();
                                root.details = null;
                                root.confirmForget = false;
                            }
                        }
                    }
                    ActionButton {
                        text: root.confirmForget ? "Cancel" : "Close details"
                        onClicked: {
                            if (root.confirmForget)
                                root.confirmForget = false;
                            else
                                root.details = null;
                        }
                    }
                }
                SectionLabel {
                    visible: !!root.details && !root.details.paired
                    text: "Pairing codes and confirmation appear above. Advanced device management is also available."
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    visible: !!root.details && !root.details.paired
                    text: "Advanced Bluetooth settings"
                    onClicked: {
                        Quickshell.execDetached(["blueman-manager"]);
                        root.ui.close();
                    }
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
            ActionButton {
                visible: root.compact
                text: "Bluetooth settings…"
                symbol: "settings"
                onClicked: root.ui.settingsTo("bluetooth")
            }
        }
    }
}
