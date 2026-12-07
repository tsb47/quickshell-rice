import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Networking
import Quickshell.Io
import ".."

Card {
    id: root
    property var wifi
    property var wired
    property var ui
    property bool compact: false
    property bool browsing: true
    readonly property var currentNetwork: wifi && wifi.networks ? wifi.networks.values.find(n => n.connected) || null : null
    onBrowsingChanged: if (!browsing && wifi && ownsScan) {
        wifi.scannerEnabled = false;
        ownsScan = false;
        scanTimer.stop();
    }
    property var rows: []
    property var selected: null
    property string error: ""
    property bool busy: false
    readonly property bool operationBusy: busy || connectionAction.running
    property bool disconnecting: false
    property bool showPassword: false
    property bool ownsScan: false
    property var savedConnections: []
    property bool showSaved: !compact
    property string forgetUuid: ""
    property var details: ({})
    Process {
        id: detailsProcess
        command: ["python3", Paths.helper("rice-network"), "details"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.details = JSON.parse(text);
                } catch (e) {
                    root.details = {};
                }
            }
        }
    }
    function refreshDetails() {
        if (!detailsProcess.running)
            detailsProcess.running = true;
    }
    Process {
        id: savedProcess
        command: ["python3", Paths.helper("rice-network"), "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.savedConnections = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: connectionAction
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.error = r.ok ? "" : r.message;
                } catch (e) {
                    root.error = "Connection operation failed";
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0 && !root.error)
                root.error = "Connection operation failed. Check its status and try again.";
            savedProcess.running = true;
        }
    }
    function savedAction(action, uuid) {
        if (operationBusy)
            return;
        error = "";
        connectionAction.command = ["python3", Paths.helper("rice-network"), action, uuid];
        connectionAction.running = true;
    }
    readonly property bool needsPassword: !!selected && !selected.connected && !selected.known && selected.security !== WifiSecurityType.Open
    implicitHeight: body.implicitHeight + pad * 2

    function refresh() {
        refreshDetails();
        const values = wifi && wifi.networks ? wifi.networks.values : [];
        const sorted = values.slice().sort((a, b) => Number(b.connected) - Number(a.connected) || Number(b.known) - Number(a.known) || b.signalStrength - a.signalStrength);
        rows = rows.length ? rows.filter(n => values.indexOf(n) >= 0).concat(sorted.filter(n => rows.indexOf(n) < 0)) : sorted;
        if (selected && values.indexOf(selected) < 0) {
            selected = null;
            if (busy)
                error = "The selected network is no longer available. Refresh and try again.";
            busy = false;
            attempt.stop();
            password.clear();
        }
    }
    function scan() {
        if (!wifi || !Networking.wifiEnabled)
            return;
        if (!wifi.scannerEnabled) {
            wifi.scannerEnabled = true;
            ownsScan = true;
        }
        scanTimer.restart();
    }
    function choose(network) {
        if (operationBusy)
            return;
        selected = network;
        error = "";
        password.clear();
        showPassword = false;
        if (needsPassword)
            Qt.callLater(() => password.forceActiveFocus());
    }
    function connectSelected() {
        if (!selected || operationBusy || (needsPassword && password.text.length === 0))
            return;
        error = "";
        busy = true;
        disconnecting = false;
        attempt.restart();
        if (needsPassword) {
            selected.connectWithPsk(password.text);
            password.clear();
        } else
            selected.connect();
    }
    function disconnectSelected() {
        if (!selected || operationBusy)
            return;
        error = "";
        busy = true;
        disconnecting = true;
        attempt.restart();
        selected.disconnect();
    }
    Component.onCompleted: {
        NetworkStatus.start();
        refresh();
        refreshDetails();
        savedProcess.running = true;
        if (!!root.wifi && Networking.wifiEnabled)
            scan();
    }
    Component.onDestruction: if (wifi && ownsScan)
        wifi.scannerEnabled = false
    Connections {
        target: root.wifi ? root.wifi.networks : null
        function onValuesChanged() {
            root.refresh();
        }
    }
    Connections {
        target: root.selected
        ignoreUnknownSignals: true
        function onConnectedChanged() {
            if (root.selected && ((root.disconnecting && !root.selected.connected) || (!root.disconnecting && root.selected.connected))) {
                root.busy = false;
                attempt.stop();
                root.error = "";
            }
        }
        function onConnectionFailed(reason) {
            root.busy = false;
            attempt.stop();
            root.error = "Could not connect. Check the password and signal, then try again.";
        }
    }
    Timer {
        id: scanTimer
        interval: 7000
        onTriggered: {
            if (root.wifi && root.ownsScan)
                root.wifi.scannerEnabled = false;
            root.ownsScan = false;
            root.refresh();
        }
    }
    Timer {
        id: attempt
        interval: 30000
        onTriggered: {
            root.busy = false;
            root.error = "The connection is taking longer than expected. Check its status before retrying.";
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
                    symbol: "network"
                    title: "Network"
                    meta: root.wired ? "Ethernet" : root.currentNetwork ? root.currentNetwork.name : !root.wifi ? "No Wi-Fi adapter" : Networking.wifiEnabled ? "Wi-Fi on · Disconnected" : "Wi-Fi off"
                }
                Toggle {
                    checked: Networking.wifiEnabled
                    label: "Wi-Fi enabled"
                    enabled: !!root.wifi && !root.operationBusy
                    onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }
            BodyText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: NetworkStatus.vpnNames.length ? "VPN · " + NetworkStatus.vpnNames.join(", ") : "VPN · Not connected"
            }
            Divider {}
            SectionHeader {
                text: "Connection"
            }
            Row {
                width: parent.width
                spacing: 14
                Column {
                    spacing: 2
                    Text {
                        text: "IP ADDRESS"
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeMicro
                        font.letterSpacing: 1
                    }
                    Text {
                        text: root.details.ip || "—"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
                Column {
                    spacing: 2
                    Text {
                        text: "GATEWAY"
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeMicro
                        font.letterSpacing: 1
                    }
                    Text {
                        text: root.details.gateway || "—"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
                Column {
                    spacing: 2
                    Text {
                        text: "SIGNAL"
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeMicro
                        font.letterSpacing: 1
                    }
                    Text {
                        text: (root.details.signal === null || root.details.signal === undefined) ? "—" : root.details.signal + "%"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
                Column {
                    spacing: 2
                    Text {
                        text: "BAND"
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeMicro
                        font.letterSpacing: 1
                    }
                    Text {
                        text: root.details.band || "—"
                        color: Theme.text
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeCompact
                    }
                }
            }
            Row {
                visible: !!(root.details.dns && root.details.dns.length)
                spacing: 6
                Text {
                    text: "DNS"
                    color: Theme.faint
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCaption
                    font.letterSpacing: 1
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: (root.details.dns || []).join(", ")
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeCompact
                }
            }
            Row {
                visible: root.browsing
                spacing: 8
                ActionButton {
                    text: scanTimer.running ? "Scanning…" : "Refresh networks"
                    enabled: !!root.wifi && Networking.wifiEnabled && !scanTimer.running
                    onClicked: root.scan()
                }
                ActionButton {
                    text: "Settings"
                    onClicked: {
                        Quickshell.execDetached(["nm-connection-editor"]);
                        root.ui.close();
                    }
                }
            }
            SectionHeader {
                visible: root.browsing
                text: "Networks"
            }
            Divider {
                visible: root.browsing
            }
            ListView {
                visible: root.browsing
                width: parent.width
                height: contentHeight
                clip: true
                model: root.rows
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                delegate: MenuRow {
                    required property var modelData
                    width: ListView.view.width
                    text: modelData.name
                    symbol: "network"
                    subtext: modelData.connected ? "Connected · Click for details" : modelData.stateChanging ? "Connecting…" : modelData.known ? "Saved network" : modelData.security === WifiSecurityType.Open ? "Open network" : "Password required"
                    trailing: Math.round(modelData.signalStrength * 100) + "%"
                    active: modelData.connected
                    enabled: !root.operationBusy
                    onClicked: root.choose(modelData)
                }
            }
            SectionLabel {
                visible: root.browsing && root.rows.length === 0
                text: scanTimer.running ? "Looking for nearby networks…" : Networking.wifiEnabled ? "No networks found. Try refreshing." : "Turn Wi-Fi on to see nearby networks."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            Column {
                visible: root.browsing && !!root.selected
                width: parent.width
                spacing: 10
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.border
                }
                Text {
                    text: root.selected ? root.selected.name : ""
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLabel
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
                Row {
                    visible: root.needsPassword
                    width: parent.width
                    spacing: 8
                    Field {
                        id: password
                        width: parent.width - 48
                        placeholderText: "Wi-Fi password"
                        Accessible.name: "Wi-Fi password"
                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                        enabled: !root.operationBusy
                        onAccepted: root.connectSelected()
                    }
                    ActionButton {
                        symbol: "eye"
                        tooltip: root.showPassword ? "Hide password" : "Show password"
                        primary: root.showPassword
                        onClicked: root.showPassword = !root.showPassword
                    }
                }
                Row {
                    spacing: 8
                    ActionButton {
                        text: root.busy ? (root.disconnecting ? "Disconnecting…" : "Connecting…") : root.selected && root.selected.connected ? "Disconnect" : "Connect"
                        primary: !!root.selected && !root.selected.connected
                        enabled: !root.operationBusy && (!root.needsPassword || password.text.length > 0)
                        onClicked: root.selected.connected ? root.disconnectSelected() : root.connectSelected()
                    }
                    ActionButton {
                        text: "Close details"
                        enabled: !root.operationBusy
                        onClicked: {
                            root.selected = null;
                            password.clear();
                            root.error = "";
                        }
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
                text: "Network & VPN settings…"
                symbol: "settings"
                onClicked: root.ui.settingsTo("network")
            }
            ActionButton {
                text: root.showSaved ? "Hide saved connections" : "Saved networks & VPN"
                onClicked: {
                    root.showSaved = !root.showSaved;
                    if (root.showSaved)
                        savedProcess.running = true;
                }
            }
            Column {
                visible: root.showSaved
                width: parent.width
                spacing: 8
                Repeater {
                    model: root.savedConnections
                    Column {
                        required property var modelData
                        width: parent.width
                        spacing: 4
                        SectionLabel {
                            width: parent.width
                            elide: Text.ElideRight
                            text: parent.modelData.name + " · " + parent.modelData.kind + (parent.modelData.active ? " · Active" : "")
                        }
                        Row {
                            spacing: 6
                            ActionButton {
                                text: parent.parent.modelData.active ? "Disconnect" : "Connect"
                                enabled: !root.operationBusy
                                onClicked: root.savedAction(parent.parent.modelData.active ? "down" : "up", parent.parent.modelData.uuid)
                            }
                            ActionButton {
                                text: root.forgetUuid === parent.parent.modelData.uuid ? "Confirm forget" : "Forget…"
                                enabled: !root.operationBusy
                                onClicked: {
                                    const id = parent.parent.modelData.uuid;
                                    if (root.forgetUuid === id) {
                                        root.savedAction("delete", id);
                                        root.forgetUuid = "";
                                    } else
                                        root.forgetUuid = id;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
