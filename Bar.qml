import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Wayland
import "popups"
import "Schema.js" as Schema
import "."

PanelWindow {
    id: bar
    property var screenInfo
    property var ui
    property var settings
    property var stats
    readonly property var ownerWindow: bar
    property string menuId: ""
    property var popupAnchor: null
    readonly property var popupContent: popover.loadedContent
    readonly property string screenName: screenInfo ? screenInfo.name : ""
    readonly property bool atBottom: settings.data.bar_position === "bottom"
    readonly property bool compact: settings.data.bar_density === "compact"
    readonly property color surface: settings.data.theme_bar_override ? settings.data.bar_background : Theme.panel
    readonly property color accent: settings.data.theme_bar_override ? settings.data.bar_accent : Theme.accent
    readonly property var options: settings.data.bar_widget_settings
    readonly property var popupSpec: ModuleSettings.popup(bar.menuId)
    readonly property int inset: settings.data.bar_padding
    readonly property real linkedOuterGap: settings.data.gaps_out
    readonly property real linkedInnerGap: settings.data.gaps_in
    readonly property real effectiveRadius: settings.data.bar_link_windows ? settings.data.rounding : settings.data.bar_radius
    readonly property bool islandStyle: settings.data.bar_style === "islands"
    readonly property int edgeInset: islandStyle ? 0 : inset
    readonly property real effectiveMargin: settings.data.bar_link_windows || islandStyle ? linkedOuterGap : settings.data.bar_margin_x
    readonly property real effectiveEdgeGap: settings.data.bar_link_windows || islandStyle ? linkedOuterGap : settings.data.bar_margin_y
    readonly property real effectiveGroupGap: islandStyle ? linkedInnerGap : settings.data.bar_group_gap
    readonly property real effectiveSpacing: islandStyle && settings.data.bar_island_mode === "modules" ? linkedInnerGap : settings.data.bar_spacing
    readonly property bool solidStyle: settings.data.bar_style === "solid"
    readonly property color itemText: Theme.barText(surface)
    readonly property color itemSubtext: Theme.barSubtext(surface)
    readonly property color itemAccent: Theme.barAccent(surface)
    readonly property color itemBorder: Theme.barBorder(surface)
    readonly property color surfaceFill: Qt.rgba(surface.r, surface.g, surface.b, settings.data.bar_opacity)
    readonly property var localMonitor: Hyprland.monitors.values.find(m => m.name === screenName) || null
    readonly property int activeWorkspace: localMonitor && localMonitor.activeWorkspace ? localMonitor.activeWorkspace.id : 1
    readonly property var hiddenModules: leftZone.hiddenIds.concat(centerZone.hiddenIds, rightZone.hiddenIds)
    readonly property var layout: settings.data.bar_layout
    readonly property var workspaceIds: Schema.workspaceIds(Hyprland.workspaces ? Hyprland.workspaces.values.map(w => ({
                id: w.id,
                occupied: !!(w.toplevels && w.toplevels.values.length)
            })) : [], activeWorkspace, options.workspaces ? options.workspaces.base : 4)
    screen: screenInfo
    readonly property var monitorState: DesktopState.monitors.find(m => m.name === screenName) || null
    readonly property bool fullscreen: !!monitorState && !!monitorState.activeWorkspace && DesktopState.clients.some(w => w.monitor === monitorState.id && w.workspace.id === monitorState.activeWorkspace.id && w.fullscreen === 2)
    readonly property bool autoHide: settings.data.bar_autohide
    readonly property bool pinned: (ui.screen === screenName || !ui.screen) && (ui.stage || ui.helpOpen || ui.active.length > 0)
    readonly property bool available: settings.ready && !!screenInfo && screenInfo.width > 0 && settings.data.bar_visible && (!(settings.data.bar_hide_fullscreen && fullscreen) || ui.stage)
    property bool revealed: false
    property bool hovered: false
    property bool initialized: false
    property string hoveredModule: ""
    readonly property bool popupHovered: popover.pointerInside
    readonly property var hoverableModules: ["clock", "weather", "audio", "network", "bluetooth", "battery", "notifications", "agent", "display", "media", "system", "power"]
    readonly property bool drawerPinned: {
        const right = layout && layout.right ? layout.right : [];
        const active = ui.active === "context" ? ui.contextModule : ui.active;
        return active.length > 0 && active !== "power" && right.indexOf(active) >= 0;
    }
    readonly property bool drawerOpen: hovered || ui.stage || drawerPinned
    readonly property bool revealSensorVisible: edge.visible
    Component.onCompleted: {
        initialized = true;
        if (autoHide)
            scheduleHide();
    }
    function reveal() {
        revealed = true;
        hideTimer.stop();
        scheduleHide();
    }
    function scheduleHide() {
        if (autoHide && !pinned && !barHover.hovered && !edgeArea.containsMouse)
            hideTimer.restart();
        else
            hideTimer.stop();
    }
    function hoverPopupId(id) {
        return id === "title" ? "windows" : id;
    }
    function resetSessionState() {
        hoveredModule = "";
        hoverClose.stop();
        if (ui)
            ui.close();
    }
    function armResumeHover() {
        resumeHover.remaining = 5;
        resumeHover.restart();
    }
    function hoverModule(id, entered) {
        if (hoverableModules.indexOf(id) < 0)
            return;
        if (entered) {
            hoveredModule = id;
            hoverClose.stop();
            if (ui.pinned && !ui.active.length)
                ui.pinned = false;
            if (ui.pinned)
                return;
            ui.preview(hoverPopupId(id), screenName);
        } else {
            if (hoveredModule === id)
                hoveredModule = "";
            scheduleHoverClose();
        }
    }
    function scheduleHoverClose() {
        if (ui && !ui.pinned && ui.active.length > 0 && hoveredModule.length === 0 && !popupHovered)
            hoverClose.restart();
    }
    onAutoHideChanged: if (initialized) {
        revealed = true;
        scheduleHide();
    }
    onPinnedChanged: if (initialized) {
        if (!pinned)
            revealed = true;
        scheduleHide();
    }
    Timer {
        id: hideTimer
        interval: bar.settings.data.bar_hide_delay
        onTriggered: if (!bar.pinned && !barHover.hovered && !edgeArea.containsMouse)
            bar.revealed = false
    }
    Timer {
        id: hoverClose
        interval: 260
        onTriggered: if (bar.ui && !bar.ui.pinned && !bar.popupHovered && bar.hoveredModule.length === 0)
            bar.ui.close()
    }
    Connections {
        target: SessionActivity
        function onLockedChanged() {
            if (SessionActivity.locked)
                bar.resetSessionState();
            else {
                bar.hoveredModule = "";
                bar.armResumeHover();
            }
        }
        function onActiveChanged() {
            if (!SessionActivity.active)
                bar.resetSessionState();
            else {
                bar.hoveredModule = "";
                bar.armResumeHover();
            }
        }
    }
    Timer {
        id: resumeHover
        interval: 300
        repeat: true
        property int remaining: 0
        onTriggered: {
            if (remaining > 0)
                remaining--;
            if (remaining <= 0)
                stop();
            if (!SessionActivity.active || bar.ui.stage || bar.ui.pinned)
                return;
            for (const id of bar.hoverableModules) {
                const t = bar.targetFor(id);
                if (t && t.hovered === true) {
                    bar.hoverModule(id, true);
                    stop();
                    break;
                }
            }
        }
    }
    visible: available && (!autoHide || revealed || pinned)
    anchors {
        top: !bar.atBottom
        bottom: bar.atBottom
        left: true
        right: true
    }
    margins {
        top: bar.atBottom || bar.settings.data.bar_style === "solid" ? 0 : bar.effectiveEdgeGap
        bottom: !bar.atBottom || bar.settings.data.bar_style === "solid" ? 0 : bar.effectiveEdgeGap
        left: bar.settings.data.bar_style === "solid" ? 0 : bar.effectiveMargin
        right: bar.settings.data.bar_style === "solid" ? 0 : bar.effectiveMargin
    }
    implicitHeight: Math.max(settings.data.bar_height, settings.data.bar_icon_size + 12, settings.data.bar_font_size + 12, options.clock && options.clock.style === "stacked" && options.clock.showDate ? settings.data.bar_font_size + 28 : 0)
    exclusiveZone: autoHide ? 0 : implicitHeight + (atBottom ? margins.bottom : margins.top) + settings.data.bar_window_gap
    color: "transparent"
    focusable: false
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "rice-bar"
    SystemClock {
        id: clock
        precision: bar.options.clock && bar.options.clock.seconds && (bar.layout.left.indexOf("clock") >= 0 || bar.layout.center.indexOf("clock") >= 0 || bar.layout.right.indexOf("clock") >= 0) ? SystemClock.Seconds : SystemClock.Minutes
    }
    readonly property date now: clock.date
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sinkMuted: !!(sink && sink.audio && sink.audio.muted)
    readonly property int volume: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    PwObjectTracker {
        objects: [bar.sink, bar.source].filter(Boolean)
    }
    Timer {
        id: warmUp
        running: true
        interval: 1200
    }
    onVolumeChanged: if (!warmUp.running && sink && ui.active !== "audio" && !ui.stage)
        feedback.reveal()
    onSinkMutedChanged: if (!warmUp.running && sink && ui.active !== "audio" && !ui.stage)
        feedback.reveal()
    VolumeFeedback {
        id: feedback
        screen: bar.screen
        value: bar.volume
        muted: bar.sinkMuted
    }
    readonly property var devices: Networking.devices ? Networking.devices.values : []
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) || null
    readonly property var activeWifi: wifi && wifi.networks ? wifi.networks.values.find(n => n.connected) || null : null
    readonly property int bluetoothCount: Bluetooth.devices ? Bluetooth.devices.values.filter(d => d.connected).length : 0
    readonly property var battery: UPower.displayDevice
    readonly property bool batteryReady: !!(battery && battery.ready && battery.isPresent)
    readonly property int batteryPct: batteryReady ? Math.round(battery.percentage * 100) : 0
    readonly property bool charging: batteryReady && (battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged)
    readonly property var player: Mpris.players ? Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Playing) || Mpris.players.values[0] || null : null
    function targetFor(id) {
        if (id === "overflow")
            return popupAnchor;
        const key = id === "context" ? ui.contextModule : id === "windows" ? "title" : id;
        return leftZone.itemFor(key) || centerZone.itemFor(key) || rightZone.itemFor(key);
    }
    function activate(id) {
        const target = targetFor(id);
        if (target)
            target.activate();
    }
    Connections {
        target: bar.ui
        function onActiveChanged() {
            if (bar.ui.active)
                bar.menuId = bar.ui.active;
        }
    }
    PanelWindow {
        id: edge
        screen: bar.screenInfo
        visible: bar.available && bar.autoHide && !bar.pinned && (!bar.revealed || edgeArea.containsMouse)
        anchors {
            top: !bar.atBottom
            bottom: bar.atBottom
            left: true
            right: true
        }
        implicitHeight: 3
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "rice-bar-reveal"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Rectangle {
            anchors.fill: parent
            color: Theme.border
            opacity: .12
        }
        MouseArea {
            id: edgeArea
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            hoverEnabled: true
            onEntered: edgeDelay.restart()
            onExited: {
                edgeDelay.stop();
                bar.scheduleHide();
            }
        }
        Timer {
            id: edgeDelay
            interval: 100
            onTriggered: if (edgeArea.containsMouse)
                bar.reveal()
        }
    }
    Item {
        anchors.fill: parent
        HoverHandler {
            id: barHover
            blocking: false
            onHoveredChanged: {
                bar.hovered = hovered;
                if (hovered)
                    bar.revealed = true;
                bar.scheduleHide();
            }
        }
        Rectangle {
            anchors.fill: parent
            visible: bar.settings.data.bar_style !== "islands"
            radius: bar.settings.data.bar_style === "solid" ? 0 : bar.effectiveRadius
            color: bar.surfaceFill
            border.width: bar.settings.data.bar_border
            border.color: Theme.border
        }
        BarZone {
            id: leftZone
            bar: ownerWindow
            zone: "left"
            x: bar.edgeInset
            y: bar.islandStyle ? 0 : 3
            width: Math.max(0, centerZone.x - bar.effectiveGroupGap - x)
            height: bar.islandStyle ? bar.height : bar.height - 6
        }
        BarZone {
            id: centerZone
            bar: ownerWindow
            zone: "center"
            x: Math.max(bar.edgeInset, Math.min(bar.width - width - bar.edgeInset, bar.width / 2 - (bar.settings.data.bar_clock_centered ? clockCenter : width / 2)))
            y: bar.islandStyle ? 0 : 3
            width: Math.min(naturalWidth, bar.width * .45)
            height: bar.islandStyle ? bar.height : bar.height - 6
        }
        BarZone {
            id: rightZone
            bar: ownerWindow
            zone: "right"
            x: centerZone.x + centerZone.width + bar.effectiveGroupGap
            y: bar.islandStyle ? 0 : 3
            width: Math.max(0, bar.width - x - bar.edgeInset)
            height: bar.islandStyle ? bar.height : bar.height - 6
        }
    }
    Popover {
        id: popover
        host: bar
        target: bar.targetFor(bar.menuId)
        popupId: bar.menuId
        ui: bar.ui
        screenName: bar.screenName
        onPointerInsideChanged: {
            if (popover.pointerInside)
                hoverClose.stop();
            else
                bar.scheduleHoverClose();
        }
        alignRight: bar.popupSpec.alignRight
        contentWidth: bar.popupSpec.width
        content: bar.menuId === "context" ? contextContent : bar.menuId === "dictation" ? dictationContent : bar.menuId === "notifications" ? notificationContent : bar.menuId === "overflow" ? overflowContent : bar.menuId === "windows" || bar.menuId === "workspaces" ? windowsContent : bar.menuId === "clock" ? clockContent : bar.menuId === "audio" ? audioContent : bar.menuId === "network" ? networkContent : bar.menuId === "bluetooth" ? bluetoothContent : bar.menuId === "battery" ? batteryContent : bar.menuId === "weather" ? weatherContent : bar.menuId === "agent" ? agentContent : bar.menuId === "display" ? displayContent : bar.menuId === "media" ? mediaContent : bar.menuId === "system" ? systemContent : powerContent
    }
    Component {
        id: clockContent
        ClockPopup {
            ui: bar.ui
            settings: bar.settings
        }
    }
    Component {
        id: contextContent
        ModuleContext {
            bar: ownerWindow
        }
    }
    Component {
        id: dictationContent
        DictationQuick {
            ui: bar.ui
        }
    }
    Component {
        id: notificationContent
        NotificationPopup {
            ui: bar.ui
        }
    }
    Component {
        id: audioContent
        SoundQuick {
            sink: bar.sink
            source: bar.source
            ui: bar.ui
        }
    }
    Component {
        id: windowsContent
        WindowPopup {
            ui: bar.ui
            settings: bar.settings
            workspaceMode: bar.menuId === "workspaces"
        }
    }
    Component {
        id: overflowContent
        Card {
            implicitHeight: overflowBody.implicitHeight + pad * 2
            Flickable {
                anchors.fill: parent
                anchors.margins: parent.pad
                clip: true
                contentHeight: overflowBody.implicitHeight
                Column {
                    id: overflowBody
                    width: parent.width
                    spacing: 4
                    DialogHeader {
                        width: parent.width
                        symbol: "more"
                        title: "More controls"
                        meta: "Hidden bar buttons"
                    }
                    Repeater {
                        model: bar.hiddenModules
                        Row {
                            required property string modelData
                            width: parent.width
                            spacing: 4
                            MenuRow {
                                width: parent.width - 44
                                text: Schema.names[parent.modelData]
                                onClicked: bar.activate(parent.modelData)
                            }
                            ActionButton {
                                symbol: "settings"
                                tooltip: "Configure " + Schema.names[parent.modelData]
                                onClicked: bar.ui.configureModule(parent.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: networkContent
        NetworkPopup {
            wifi: bar.wifi
            wired: bar.wired
            ui: bar.ui
            compact: true
        }
    }
    Component {
        id: bluetoothContent
        BluetoothPopup {
            ui: bar.ui
            compact: true
        }
    }
    Component {
        id: batteryContent
        BatteryPopup {
            device: bar.battery
            ui: bar.ui
        }
    }
    Component {
        id: weatherContent
        WeatherPopup {
            ui: bar.ui
            settings: bar.settings
        }
    }
    Component {
        id: agentContent
        AgentPopup {
            ui: bar.ui
            settings: bar.settings
        }
    }
    Component {
        id: displayContent
        DisplayPopup {
            ui: bar.ui
        }
    }
    Component {
        id: powerContent
        PowerPopup {
            ui: bar.ui
            settings: bar.settings
        }
    }
    Component {
        id: mediaContent
        MediaPopup {
            player: bar.player
        }
    }
    Component {
        id: systemContent
        SystemPopup {
            stats: bar.stats
        }
    }
}
