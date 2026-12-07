import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import ".."

// Left drawer: the controls used most often, without opening the full Stage
// editor. Every row is a shortcut into the matching section of that editor.
Item {
    id: root

    property var ui
    property var settings
    property var bar
    readonly property bool drawerActive: !!ui && ui.drawer === "settings"
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: bar ? bar.wifi : null
    readonly property var currentNetwork: wifi && wifi.networks ? (wifi.networks.values.find(n => n.connected) || null) : null
    readonly property int volume: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property int connectedDevices: bar ? bar.bluetoothCount : 0

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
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

            Row {
                width: parent.width
                Column {
                    width: parent.width - 88
                    spacing: 2
                    SectionLabel {
                        text: "QUICK SETTINGS"
                    }
                    Text {
                        text: Qt.formatDateTime(clock.date, "dddd d MMMM")
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.typeLarge
                        font.weight: Font.DemiBold
                    }
                }
                ActionButton {
                    text: "Close"
                    symbol: "close"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.ui.closeDrawer()
                }
            }

            // Most-used toggles ---------------------------------------------
            Row {
                width: parent.width
                spacing: 7
                QuickTile {
                    width: (parent.width - 14) / 3
                    symbol: "network"
                    label: "Wi-Fi"
                    meta: Networking.wifiEnabled ? (root.currentNetwork ? root.currentNetwork.name : "On") : "Off"
                    active: Networking.wifiEnabled
                    enabled: !!root.wifi
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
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
                    width: parent.width - 104
                    value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                    label: "Output volume"
                    enabled: !!root.sink && !!root.sink.audio
                    onMoved: value => {
                        if (root.sink && root.sink.audio)
                            root.sink.audio.volume = value;
                    }
                }
                Text {
                    width: 40
                    height: 36
                    text: root.volume + "%"
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeSmall
                }
            }
            Text {
                width: parent.width
                text: root.sink ? (root.sink.description || root.sink.name || "Audio output") : "No audio output found"
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeCaption
                elide: Text.ElideRight
            }

            // Display --------------------------------------------------------
            SectionHeader {
                text: "Display"
            }
            Row {
                width: parent.width
                spacing: 10
                BrightnessControl {
                    width: parent.width - 124
                    showTitle: false
                    showHint: false
                    active: root.drawerActive
                }
                Column {
                    width: 114
                    spacing: 6
                    SectionLabel {
                        text: "Night light"
                    }
                    Row {
                        spacing: 8
                        Toggle {
                            id: nightlightToggle
                            checked: root.settings ? root.settings.data.nightlight_enabled === true : false
                            onCheckedChanged: {
                                if (!root.settings)
                                    return;
                                if (checked === (root.settings.data.nightlight_enabled === true))
                                    return;
                                root.settings.change("nightlight_enabled", checked);
                                Quickshell.execDetached([Paths.helper("rice-nightlight"), "apply", "--enabled", checked ? "true" : "false"]);
                            }
                        }
                        Text {
                            text: nightlightToggle.checked ? "On" : "Off"
                            color: nightlightToggle.checked ? Theme.accent : Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeSmall
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // Appearance -----------------------------------------------------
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
            SettingToggle {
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

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hairline
            }

            // Design shortcuts ----------------------------------------------
            SectionHeader {
                text: "Design"
            }
            Grid {
                id: designGrid
                width: parent.width
                columns: 2
                spacing: 6
                Repeater {
                    model: [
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

            // System shortcuts ----------------------------------------------
            SectionHeader {
                text: "System"
            }
            Grid {
                id: systemGrid
                width: parent.width
                columns: 2
                spacing: 6
                Repeater {
                    model: [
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
                width: parent.width
                text: "Open full settings"
                symbol: "settings"
                primary: true
                onClicked: root.ui.openDesign("look")
            }
        }
    }
}
