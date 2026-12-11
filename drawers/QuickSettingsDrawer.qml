import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import ".."

// Left drawer: the controls used most often, without opening the full Stage
// editor. Every row is a shortcut into the matching section of that editor.
Item {
    id: root

    property var ui
    property var settings
    property var bar
    property var stats: null

    readonly property bool drawerActive: !!ui && ui.drawer === "settings"
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: bar ? bar.wifi : null
    readonly property var currentNetwork: wifi && wifi.networks ? (wifi.networks.values.find(n => n.connected) || null) : null
    readonly property int wifiSignal: currentNetwork && currentNetwork.signalStrength !== undefined ? Math.round(currentNetwork.signalStrength * 100) : -1
    readonly property int volume: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property int connectedDevices: bar ? bar.bluetoothCount : 0
    readonly property var player: bar ? bar.player : null
    readonly property bool hasPlayer: !!player
    readonly property bool playing: hasPlayer && player.playbackState === MprisPlaybackState.Playing
    readonly property var outputs: Pipewire.nodes ? Pipewire.nodes.values.filter(n => n && !n.isStream && n.isSink && n.audio) : []
    readonly property var outputChoices: {
        const list = outputs.map(n => ({
                    label: n.description || n.name || "Audio output",
                    value: n
                }));
        return list.length > 0 ? list : [
            {
                label: "No audio output",
                value: null
            }
        ];
    }

    property string query: ""
    property bool designOpen: false
    property bool systemOpen: false
    property bool appearanceMore: false

    readonly property string nightMode: root.settings ? String(root.settings.data.nightlight_mode || "off") : "off"
    readonly property string nightModeLabel: nightMode === "auto" ? "Auto" : nightMode === "on" ? "On" : "Off"
    function cycleNightLight() {
        if (!root.settings)
            return;
        Quickshell.execDetached([Paths.helper("rice-nightlight"), "cycle"]);
    }

    readonly property bool searching: query.trim().length > 0
    readonly property var designItems: [
        {
            label: "Wallpaper",
            symbol: "screen",
            tab: "wallpaper"
        },
        {
            label: "Windows",
            symbol: "stage",
            tab: "look"
        },
        {
            label: "Bar",
            symbol: "workspaces",
            tab: "bar"
        },
        {
            label: "Drawers",
            symbol: "more",
            tab: "drawers"
        },
        {
            label: "Widgets",
            symbol: "system",
            tab: "widgets"
        },
        {
            label: "Motion",
            symbol: "clock",
            tab: "animations"
        },
        {
            label: "Launcher",
            symbol: "search",
            tab: "launcher"
        },
        {
            label: "Fonts & styles",
            symbol: "note",
            tab: "styles"
        },
        {
            label: "Wallpaper colours",
            symbol: "eye",
            tab: "colours"
        }
    ]
    readonly property var systemItems: [
        {
            label: "Sound",
            symbol: "audio",
            page: "sound"
        },
        {
            label: "Network",
            symbol: "network",
            page: "network"
        },
        {
            label: "Bluetooth",
            symbol: "bluetooth",
            page: "bluetooth"
        },
        {
            label: "Power",
            symbol: "power",
            page: "power"
        },
        {
            label: "Displays",
            symbol: "screen",
            page: "display"
        },
        {
            label: "Notifications",
            symbol: "notifications",
            page: "notifications"
        },
        {
            label: "Lock & sleep",
            symbol: "lock",
            page: "lock"
        },
        {
            label: "Shortcuts",
            symbol: "help",
            page: "shortcuts"
        },
        {
            label: "Agents",
            symbol: "agent",
            page: "agents"
        },
        {
            label: "System monitor",
            symbol: "system",
            page: "about"
        }
    ]
    readonly property var visibleDesign: {
        const q = query.trim().toLowerCase();
        const list = q.length > 0 ? designItems.filter(item => item.label.toLowerCase().indexOf(q) >= 0) : designItems;
        return q.length > 0 || designOpen ? list : list.slice(0, 6);
    }
    readonly property var visibleSystem: {
        const q = query.trim().toLowerCase();
        const list = q.length > 0 ? systemItems.filter(item => item.label.toLowerCase().indexOf(q) >= 0) : systemItems;
        return q.length > 0 || systemOpen ? list : list.slice(0, 6);
    }
    readonly property bool noMatches: searching && visibleDesign.length === 0 && visibleSystem.length === 0

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    onDrawerActiveChanged: {
        if (drawerActive)
            return;
        query = "";
        designOpen = false;
        systemOpen = false;
        appearanceMore = false;
        if (search)
            search.text = "";
    }

    PwObjectTracker {
        objects: root.outputs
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
                label: "QUICK SETTINGS"
                title: Qt.formatDateTime(clock.date, "dddd d MMMM")
                ui: root.ui
            }

            // Glance strip ---------------------------------------------------
            Row {
                width: parent.width
                spacing: 6
                Repeater {
                    model: [
                        {
                            symbol: "battery",
                            text: root.bar && root.bar.batteryReady ? root.bar.batteryPct + "%" : "—",
                            tint: root.bar && root.bar.batteryReady && root.bar.batteryPct <= 15 ? Theme.red : root.bar && root.bar.charging ? Theme.green : Theme.subtext
                        },
                        {
                            symbol: "system",
                            text: root.stats && root.stats.values && root.stats.values.cpu !== null ? Math.round(root.stats.values.cpu) + "%" : "—",
                            tint: root.stats && root.stats.values && root.stats.values.cpu > 85 ? Theme.red : root.stats && root.stats.values && root.stats.values.cpu > 65 ? Theme.yellow : Theme.subtext
                        },
                        {
                            symbol: "network",
                            text: root.currentNetwork ? root.currentNetwork.name : Networking.wifiEnabled ? "Wi-Fi" : "Offline",
                            tint: root.currentNetwork ? Theme.green : Theme.subtext
                        }
                    ]
                    Rectangle {
                        required property var modelData
                        width: (parent.width - 12) / 3
                        height: 30
                        radius: Theme.smallRadius
                        color: Theme.control
                        border.width: 1
                        border.color: Theme.hairline
                        Row {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            spacing: 5
                            Icon {
                                name: modelData.symbol
                                width: 14
                                height: 14
                                color: modelData.tint
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                width: Math.max(0, parent.width - 19)
                                text: modelData.text
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCaption
                                elide: Text.ElideRight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }
            }

            // Mini now-playing -------------------------------------------------
            Rectangle {
                visible: root.hasPlayer
                width: parent.width
                height: 62
                radius: Theme.smallRadius
                color: Theme.control
                border.width: 1
                border.color: Theme.hairline

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 46
                    height: 46
                    radius: 8
                    clip: true
                    color: Theme.accentFill(0.12)
                    Icon {
                        anchors.centerIn: parent
                        visible: miniArt.status !== Image.Ready
                        name: "media"
                        width: 20
                        height: 20
                        color: Theme.accent
                    }
                    Image {
                        id: miniArt
                        anchors.fill: parent
                        source: root.hasPlayer && root.player.trackArtUrl ? root.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Motion.duration(180)
                            }
                        }
                    }
                }
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 62
                    anchors.right: buttons.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Text {
                        width: parent.width
                        text: root.hasPlayer ? (root.player.trackTitle || "Unknown title") : ""
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.typeBody
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: root.hasPlayer ? (root.player.trackArtist || root.player.identity || "Media player") : ""
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeSmall
                        elide: Text.ElideRight
                    }
                }
                Row {
                    id: buttons
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    ActionButton {
                        symbol: root.playing ? "pause" : "play"
                        tooltip: root.playing ? "Pause" : "Play"
                        primary: true
                        enabled: root.hasPlayer && root.player.canTogglePlaying
                        onClicked: root.player.togglePlaying()
                    }
                    ActionButton {
                        symbol: "up"
                        tooltip: "Open now playing"
                        onClicked: root.ui.openDrawer("media", root.ui.drawerScreen)
                    }
                }
            }

            // Search -----------------------------------------------------------
            Field {
                id: search
                width: parent.width
                placeholderText: "Search shortcuts and settings pages…"
                onTextChanged: root.query = text
                Keys.onEscapePressed: function (event) {
                    if (text.length > 0) {
                        text = "";
                        root.query = "";
                        event.accepted = true;
                    }
                }
            }

            // Most-used toggles ---------------------------------------------
            Row {
                visible: !root.searching
                width: parent.width
                spacing: 7
                QuickTile {
                    width: (parent.width - 14) / 3
                    symbol: "network"
                    label: "Wi-Fi"
                    meta: Networking.wifiEnabled ? (root.currentNetwork ? root.currentNetwork.name + (root.wifiSignal >= 0 ? " · " + root.wifiSignal + "%" : "") : "On") : "Off"
                    active: Networking.wifiEnabled
                    enabled: !!root.wifi
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                    onSecondaryClicked: {
                        if (root.bar && root.bar.targetFor("network"))
                            root.bar.activate("network");
                        else
                            root.ui.openSystem("network");
                    }
                }
                QuickTile {
                    width: (parent.width - 14) / 3
                    symbol: "bluetooth"
                    label: "Bluetooth"
                    meta: root.adapter && root.adapter.enabled ? (root.connectedDevices > 0 ? root.connectedDevices + " linked" : "On") : "Off"
                    active: !!root.adapter && root.adapter.enabled
                    enabled: !!root.adapter
                    onClicked: if (root.adapter)
                        root.adapter.enabled = !root.adapter.enabled
                    onSecondaryClicked: {
                        if (root.bar && root.bar.targetFor("bluetooth"))
                            root.bar.activate("bluetooth");
                        else
                            root.ui.openSystem("bluetooth");
                    }
                }
                QuickTile {
                    width: (parent.width - 14) / 3
                    symbol: NotificationState.dnd ? "notifications-off" : "notifications"
                    label: "Quiet"
                    meta: NotificationState.dnd ? "On" : (NotificationState.count > 0 ? NotificationState.count + " new" : "Off")
                    active: NotificationState.dnd
                    tint: Theme.yellow
                    enabled: NotificationState.available
                    onClicked: NotificationState.toggle()
                }
            }

            // Sound ----------------------------------------------------------
            Column {
                visible: !root.searching
                width: parent.width
                spacing: 7
                SectionHeader {
                    text: "Sound"
                }
                Row {
                    width: parent.width
                    spacing: 8
                    ActionButton {
                        symbol: root.muted ? "muted" : "audio"
                        tooltip: root.muted ? "Unmute" : "Mute"
                        primary: root.muted
                        enabled: !!root.sink && !!root.sink.audio
                        onClicked: if (root.sink && root.sink.audio)
                            root.sink.audio.muted = !root.sink.audio.muted
                    }
                    HSlider {
                        width: parent.width - 106
                        value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                        label: "Output volume"
                        enabled: !!root.sink && !!root.sink.audio
                        onMoved: value => {
                            if (root.sink && root.sink.audio)
                                root.sink.audio.volume = value;
                        }
                    }
                    Text {
                        width: 46
                        height: 36
                        text: root.volume + "%"
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.subtext
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeSmall
                    }
                }
                Choice {
                    width: parent.width
                    choices: root.outputChoices
                    value: root.sink
                    enabled: root.outputs.length > 0
                    onChosen: value => {
                        if (value)
                            Pipewire.preferredDefaultAudioSink = value;
                    }
                }
                MenuRow {
                    width: parent.width
                    text: "Microphone & applications"
                    subtext: root.source ? (root.source.description || root.source.name || "Audio input") : "No microphone found"
                    trailing: "›"
                    symbol: "mic"
                    onClicked: root.ui.openSystem("sound")
                }
            }

            // Display --------------------------------------------------------
            Column {
                visible: !root.searching
                width: parent.width
                spacing: 7
                SectionHeader {
                    text: "Display"
                }
                BrightnessControl {
                    width: parent.width
                    showTitle: false
                    showHint: false
                    active: root.drawerActive
                }
                MenuRow {
                    width: parent.width
                    symbol: "nightlight"
                    text: "Night light"
                    subtext: root.nightMode === "auto" ? "Follows dawn and dusk" : root.nightMode === "on" ? "Warm screen until turned off" : "Screen stays neutral"
                    trailing: root.nightModeLabel
                    active: root.nightMode !== "off"
                    onClicked: root.cycleNightLight()
                }
            }

            // Appearance -----------------------------------------------------
            Column {
                visible: !root.searching
                width: parent.width
                spacing: 7
                SectionHeader {
                    text: "Appearance"
                }
                Row {
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: [
                            {
                                value: "auto",
                                label: "Auto"
                            },
                            {
                                value: "dark",
                                label: "Dark"
                            },
                            {
                                value: "light",
                                label: "Light"
                            }
                        ]
                        ActionButton {
                            required property var modelData
                            width: (parent.width - 12) / 3
                            text: modelData.label
                            primary: root.settings && root.settings.data.theme_mode === modelData.value
                            onClicked: if (root.settings)
                                root.settings.change("theme_mode", modelData.value)
                        }
                    }
                }
                SettingSlider {
                    width: parent.width
                    label: "Panel opacity"
                    value: root.settings ? root.settings.data.panel_opacity : 0.82
                    from: 0.35
                    to: 0.95
                    step: 0.01
                    percent: true
                    onChanged: value => {
                        if (root.settings)
                            root.settings.change("panel_opacity", value);
                    }
                }
                SettingToggle {
                    width: parent.width
                    label: "Animations"
                    value: root.settings ? root.settings.data.animations_enabled : true
                    onChanged: value => {
                        if (root.settings)
                            root.settings.change("animations_enabled", value);
                    }
                }
                ActionButton {
                    width: parent.width
                    text: root.appearanceMore ? "Fewer appearance options" : "More appearance options"
                    symbol: root.appearanceMore ? "up" : "down"
                    onClicked: root.appearanceMore = !root.appearanceMore
                }
                SettingToggle {
                    visible: root.appearanceMore
                    width: parent.width
                    label: "Edge drawers"
                    value: root.settings ? root.settings.data.edge_drawers !== false : true
                    onChanged: value => {
                        if (root.settings)
                            root.settings.change("edge_drawers", value);
                        if (!value)
                            root.ui.closeDrawer();
                    }
                }
                SettingToggle {
                    visible: root.appearanceMore
                    width: parent.width
                    label: "Frosted glass"
                    value: root.settings ? root.settings.data.glass_blur !== false : true
                    onChanged: value => {
                        if (root.settings)
                            root.settings.change("glass_blur", value);
                    }
                }
                ActionButton {
                    width: parent.width
                    text: "Drawer settings…"
                    symbol: "settings"
                    onClicked: root.ui.openDesign("drawers")
                }
            }

            Rectangle {
                visible: !root.searching
                width: parent.width
                height: 1
                color: Theme.hairline
            }

            // Design shortcuts ----------------------------------------------
            Column {
                visible: !root.searching || root.visibleDesign.length > 0
                width: parent.width
                spacing: 7
                SectionHeader {
                    text: root.searching ? "Design results" : "Design"
                }
                Grid {
                    id: designGrid
                    width: parent.width
                    columns: 2
                    spacing: 6
                    Repeater {
                        model: root.visibleDesign
                        MenuRow {
                            required property var modelData
                            width: (designGrid.width - designGrid.spacing) / 2
                            text: modelData.label
                            symbol: modelData.symbol
                            trailing: "›"
                            onClicked: root.ui.openDesign(modelData.tab)
                        }
                    }
                }
                ActionButton {
                    visible: !root.searching && root.designItems.length > 6
                    width: parent.width
                    text: root.designOpen ? "Show fewer design shortcuts" : "Show all " + root.designItems.length + " design shortcuts"
                    symbol: root.designOpen ? "up" : "down"
                    onClicked: root.designOpen = !root.designOpen
                }
            }

            // System shortcuts ----------------------------------------------
            Column {
                visible: !root.searching || root.visibleSystem.length > 0
                width: parent.width
                spacing: 7
                SectionHeader {
                    text: root.searching ? "System results" : "System"
                }
                Grid {
                    id: systemGrid
                    width: parent.width
                    columns: 2
                    spacing: 6
                    Repeater {
                        model: root.visibleSystem
                        MenuRow {
                            required property var modelData
                            width: (systemGrid.width - systemGrid.spacing) / 2
                            text: modelData.label
                            symbol: modelData.symbol
                            trailing: "›"
                            onClicked: root.ui.openSystem(modelData.page)
                        }
                    }
                }
                ActionButton {
                    visible: !root.searching && root.systemItems.length > 6
                    width: parent.width
                    text: root.systemOpen ? "Show fewer system shortcuts" : "Show all " + root.systemItems.length + " system shortcuts"
                    symbol: root.systemOpen ? "up" : "down"
                    onClicked: root.systemOpen = !root.systemOpen
                }
            }

            Text {
                visible: root.noMatches
                width: parent.width
                wrapMode: Text.WordWrap
                text: "No shortcuts match “" + root.query + "”. Try “sound”, “drawers” or “wallpaper”."
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeCompact
            }

            ActionButton {
                visible: !root.searching
                width: parent.width
                text: "Open full settings"
                symbol: "settings"
                primary: true
                onClicked: root.ui.openDesign("look")
            }
        }
    }
}
