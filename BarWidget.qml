import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import "."

Item {
    id: root
    property string widgetType
    property var bar
    readonly property bool hovered: widgetHover.hovered
    readonly property color itemText: bar ? bar.itemText : Theme.text
    readonly property color itemSubtext: bar ? bar.itemSubtext : Theme.subtext
    readonly property color itemAccent: bar ? bar.itemAccent : Theme.accent
    readonly property color itemBorder: bar ? bar.itemBorder : Theme.border
    readonly property var options: ModuleSettings.options(widgetType, bar.options)
    HoverHandler {
        id: widgetHover
        onHoveredChanged: if (root.bar)
            root.bar.hoverModule(root.widgetType, widgetHover.hovered)
    }
    readonly property string displayMode: ModuleSettings.labelMode(widgetType, options)
    readonly property int islandModulePad: (bar.settings.data.bar_style === "islands" && bar.settings.data.bar_island_mode === "modules") ? 8 : 0
    Rectangle {
        anchors.fill: parent
        z: -1
        visible: root.bar.settings.data.bar_style === "islands" && root.bar.settings.data.bar_island_mode === "modules"
        radius: root.bar.effectiveRadius
        color: root.bar.surfaceFill
        border.width: root.bar.settings.data.bar_border
        border.color: root.itemBorder
    }
    readonly property bool relevant: widgetType === "agent" ? AgentState.hasUsage : (options.visibility !== "active" || (widgetType === "media" ? !!bar.player : widgetType === "bluetooth" ? bar.bluetoothCount > 0 : widgetType === "battery" ? bar.batteryReady : widgetType === "dictation" ? DictationState.recording || DictationState.processing : true))
    width: widgetType === "workspaces" ? spaces.implicitWidth + root.islandModulePad * 2 : widgetType === "title" ? options.maxWidth + root.islandModulePad * 2 : widgetType === "clock" && options.style === "analog" ? height + 8 : widgetType === "clock" ? Math.max(clockMeasure.advanceWidth, options.style === "stacked" && options.showDate ? dateMeasure.advanceWidth : 0) + 20 + root.islandModulePad * 2 : button.implicitWidth
    height: bar.islandStyle ? bar.height : bar.height - 6
    readonly property date clockNow: options.zone === "utc" ? new Date(bar.now.getTime() + bar.now.getTimezoneOffset() * 60000) : bar.now
    readonly property string timeFormat: (options.format24 === false ? "h:mm" : "HH:mm") + (options.seconds ? ":ss" : "") + (options.format24 === false ? " AP" : "")
    TextMetrics {
        id: clockMeasure
        font.family: Theme.mono
        font.pixelSize: root.bar.settings.data.bar_font_size
        text: (root.options.style !== "stacked" && root.options.showDate ? "Wed 28 · " : "") + (root.options.format24 === false ? "12:58" : "23:58") + (root.options.seconds ? ":58" : "") + (root.options.format24 === false ? " PM" : "")
    }
    TextMetrics {
        id: dateMeasure
        font.family: Theme.font
        font.pixelSize: Theme.typeCaption
        text: "Wed 28 Sept"
    }
    function cycleClock() {
        const cycle = options.cycle && options.cycle.length ? options.cycle : ["24", "12", "date", "stacked", "analog"];
        const current = ModuleSettings.clockFormat(options);
        const next = cycle[(cycle.indexOf(current) + 1) % cycle.length];
        const all = JSON.parse(JSON.stringify(bar.options));
        all.clock = ModuleSettings.clockPatch(options, next);
        bar.settings.change("bar_widget_settings", all);
    }
    function cycleBattery() {
        const order = ["icon", "percentage", "time", "both"];
        const current = ModuleSettings.labelMode("battery", options);
        const next = order[(order.indexOf(current) + 1) % order.length];
        const all = JSON.parse(JSON.stringify(bar.options));
        all.battery = Object.assign({}, options, {
            display: next
        });
        bar.settings.change("bar_widget_settings", all);
    }
    function syncWeather() {
        if (widgetType !== "weather")
            return;
        WeatherState.unitOverride = options.unit || "";
        WeatherState.locationOverride = options.location || "";
        WeatherState.refreshMinutes = options.refreshMinutes || 15;
    }
    Component.onCompleted: {
        syncWeather();
        if (widgetType === "network")
            NetworkStatus.start();
    }
    onOptionsChanged: syncWeather()
    function activate() {
        const state = bar.ui;
        if (options.clickAction === "settings" && ModuleSettings.page(widgetType)) {
            state.settingsTo(ModuleSettings.page(widgetType));
            return;
        }
        if (options.clickAction === "controls" && (widgetType === "dictation" || widgetType === "notifications")) {
            state.open(widgetType, bar.screenName, true);
            return;
        }
        if (widgetType === "title" || widgetType === "workspaces")
            state.open(widgetType === "title" ? "windows" : "workspaces", bar.screenName, true);
        else if (widgetType === "stage")
            state.toggleStage();
        else if (widgetType === "dictation") {
            if (DictationState.processing || DictationState.state === "offline")
                state.open("dictation", bar.screenName, true);
            else {
                state.close();
                DictationState.toggle(state);
            }
        } else if (widgetType === "help")
            state.toggleHelp();
        else if (widgetType === "settings")
            state.toggleSettings();
        else if (widgetType === "notifications")
            state.open("notifications", bar.screenName, true);
        else if (widgetType === "agent")
            state.open("agent", bar.screenName, true);
        else if (widgetType === "media") {
            if (bar.player && bar.player.canTogglePlaying)
                bar.player.togglePlaying();
            if (state.active === "media" && state.screen === bar.screenName)
                state.pinned = true;
            else
                state.open("media", bar.screenName, true);
        } else if (widgetType === "terminal") {
            state.close();
            Quickshell.execDetached(["/usr/bin/python3", Quickshell.env("RICE_DROPDOWN_HELPER") || Paths.helper("rice-dropdown")]);
        } else
            state.open(widgetType, bar.screenName, true);
    }
    function secondary() {
        if (widgetType === "clock")
            bar.ui.context(widgetType, bar.screenName);
        else if (widgetType === "weather")
            WeatherState.notify();
        else if (widgetType === "agent")
            AgentState.launch();
        else if (widgetType === "stage")
            bar.ui.settingsTo("display");
        else
            bar.ui.context(widgetType, bar.screenName);
    }
    function label() {
        const type = widgetType;
        if (type === "agent")
            return displayMode === "cost" && AgentState.today.cost ? AgentState.money(AgentState.today.cost) : "";
        if (displayMode === "icon" && type !== "clock" && type !== "dictation" && type !== "weather")
            return "";
        if (type === "weather")
            return root.options.showTemperature !== false ? WeatherState.temperatureLabel : "";
        if (type === "notifications")
            return NotificationState.dnd ? "DND" : NotificationState.count ? String(NotificationState.count) : "";
        if (type === "clock") {
            if (options.style === "analog" || options.style === "stacked")
                return "";
            const now = options.zone === "utc" ? new Date(bar.now.getTime() + bar.now.getTimezoneOffset() * 60000) : bar.now;
            return Qt.formatDateTime(now, (options.showDate ? "ddd d · " : "") + (options.format24 !== false ? "HH:mm" : "h:mm") + (options.seconds ? ":ss" : "") + (options.format24 === false ? " AP" : ""));
        }
        if (type === "audio")
            return bar.sink ? bar.volume + "%" : "—";
        if (type === "network")
            return bar.wired ? "Ethernet" : bar.activeWifi ? bar.activeWifi.name : Networking.wifiEnabled ? "Offline" : "Wi-Fi off";
        if (type === "bluetooth")
            return bar.bluetoothCount ? String(bar.bluetoothCount) : "";
        if (type === "battery") {
            let text = displayMode === "time" ? "" : bar.batteryReady ? bar.batteryPct + "%" : "—";
            if ((displayMode === "time" || displayMode === "both") && bar.batteryReady) {
                const seconds = bar.charging ? bar.battery.timeToFull : bar.battery.timeToEmpty;
                if (seconds > 0) {
                    const minutes = Math.round(seconds / 60);
                    text += (text ? " · " : "") + (minutes >= 60 ? Math.floor(minutes / 60) + "h " : "") + (minutes % 60) + "m";
                } else if (!text)
                    text = bar.charging ? "Charging" : "Estimating…";
            }
            return text;
        }
        if (type === "dictation")
            return DictationState.recording ? "● " + Math.floor(DictationState.elapsed / 60) + ":" + String(DictationState.elapsed % 60).padStart(2, "0") : DictationState.processing ? "Transcribing" : DictationState.state === "offline" ? "Offline" : "";
        if (type === "system") {
            const s = bar.stats.values;
            const cpu = s.cpu === null ? "…" : Math.round(s.cpu) + "%";
            const memory = s.memory === null ? "…" : Math.round(s.memory) + "%";
            return displayMode === "cpu" ? cpu : displayMode === "memory" ? memory : cpu + " · " + memory;
        }
        if (type === "media")
            return bar.player ? (bar.player.trackTitle || "Media") + (displayMode === "artist" && bar.player.trackArtist ? " · " + bar.player.trackArtist : "") : "No media";
        return "";
    }
    function tooltip() {
        let status = "";
        if (widgetType === "audio")
            status = "Sound — " + (bar.sink ? bar.sink.description || bar.sink.name : "No output") + " · " + (bar.sinkMuted ? "Muted" : bar.volume + "%");
        else if (widgetType === "bluetooth") {
            const adapter = Bluetooth.defaultAdapter;
            const devices = Bluetooth.devices.values.filter(d => d.connected).map(d => (d.name || d.address) + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "% battery" : ""));
            status = !adapter ? "Bluetooth — No adapter" : !adapter.enabled ? "Bluetooth — Off" : devices.length ? "Bluetooth — " + devices.join("; ") : "Bluetooth — No connected devices";
        } else if (widgetType === "network")
            status = "Network — " + (bar.wired ? "Ethernet" : bar.activeWifi ? bar.activeWifi.name + " · " + Math.round(bar.activeWifi.signalStrength * 100) + "% signal" : Networking.wifiEnabled ? "Disconnected" : "Wi-Fi off") + (NetworkStatus.vpnNames.length ? "\nVPN: " + NetworkStatus.vpnNames.join(", ") : "");
        else if (widgetType === "battery")
            status = bar.batteryReady ? "Battery — " + bar.batteryPct + "% · " + (bar.charging ? "Charging" : "On battery") : "Battery — Unavailable";
        else if (widgetType === "display")
            status = "Display — " + (bar.screenName || "Screen") + " · brightness and scaling";
        else if (widgetType === "notifications")
            status = "Notifications — " + NotificationState.count + " retained" + (NotificationState.dnd ? " · Do Not Disturb" : "");
        else if (widgetType === "dictation")
            status = "Dictation — " + DictationState.label + " · Super+Alt+D";
        else if (widgetType === "clock")
            status = Qt.formatDateTime(clockNow, "dddd d MMMM yyyy") + " · " + (options.zone === "utc" ? "UTC" : "Local time");
        else if (widgetType === "weather")
            status = "Weather — " + (WeatherState.condition || "Unavailable") + (WeatherState.temperatureLabel ? " · " + WeatherState.temperatureLabel : "") + (WeatherState.locationName ? " · " + WeatherState.locationName : "") + (WeatherState.stale ? " · cached" : "");
        else if (widgetType === "stage")
            status = "Stage & Settings — desktop design and system settings";
        else if (widgetType === "agent")
            status = "Agents — " + AgentState.defaultAgent + (AgentState.goRequired ? " · OpenCode Go required" : "") + (AgentState.today.cost ? " · " + AgentState.money(AgentState.today.cost) + " today" : "");
        else if (widgetType === "terminal")
            status = "Drop-down terminal · Super+`";
        else if (widgetType === "media")
            status = bar.player ? "Media — " + (bar.player.trackTitle || "Unknown track") + (bar.player.trackArtist ? " · " + bar.player.trackArtist : "") + (bar.player.isPlaying ? " · Playing" : " · Paused") : "Media — No active player";
        else if (widgetType === "system")
            status = "System — CPU " + (bar.stats.values.cpu === null ? "…" : Math.round(bar.stats.values.cpu) + "%") + " · Memory " + (bar.stats.values.memory === null ? "…" : Math.round(bar.stats.values.memory) + "%");
        else
            status = widgetType.charAt(0).toUpperCase() + widgetType.slice(1);
        const action = options.clickAction === "settings" && ModuleSettings.page(widgetType) ? "Left: full settings" : options.clickAction === "controls" ? "Left: quick controls" : ModuleSettings.actions(widgetType);
        return status + "\n" + action + (widgetType === "stage" ? "\nRight: system settings" : widgetType === "clock" || widgetType === "weather" || widgetType === "agent" ? "" : "\nRight: options & configure button");
    }
    readonly property string workspaceStyle: root.options.style || "minimal"
    function greekWorkspace(id) {
        const letters = ["α", "β", "γ", "δ", "ε", "ζ", "η", "θ", "ι", "κ", "λ", "μ", "ν", "ξ", "ο", "π", "ρ", "σ", "τ", "υ", "φ", "χ", "ψ", "ω"];
        return letters[(Math.max(1, Number(id) || 1) - 1) % letters.length];
    }
    function kanjiWorkspace(id) {
        const n = Math.max(1, Math.floor(Number(id) || 1));
        const digit = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"];
        if (n < 10)
            return digit[n];
        if (n === 10)
            return "十";
        if (n < 20)
            return "十" + digit[n - 10];
        if (n < 100)
            return digit[Math.floor(n / 10)] + "十" + (n % 10 ? digit[n % 10] : "");
        return String(n);
    }
    function workspaceText(id) {
        const style = root.workspaceStyle;
        if (style === "dots" || style === "minimal" || style === "dashes")
            return "";
        if (style === "greek")
            return root.greekWorkspace(id);
        if (style === "kanji")
            return root.kanjiWorkspace(id);
        if (style === "omarchy" && root.bar.activeWorkspace === id)
            return "";
        if (style === "bracket")
            return root.bar.activeWorkspace === id ? "[" + id + "]" : String(id);
        return String(id);
    }
    function workspaceWidth(id) {
        const active = root.bar.activeWorkspace === id;
        const occupied = Hyprland.workspaces && Hyprland.workspaces.values.some(w => w.id === id && w.toplevels && w.toplevels.values.length > 0);
        if (root.workspaceStyle === "carousel")
            return active ? 42 : occupied ? 24 : 20;
        if (root.workspaceStyle === "grow")
            return active ? 34 : 24;
        if (root.workspaceStyle === "dashes")
            return 24;
        if (root.workspaceStyle === "greek" || root.workspaceStyle === "kanji")
            return 26;
        if (root.workspaceStyle === "bracket")
            return 34;
        return root.workspaceStyle === "minimal" || root.workspaceStyle === "dots" ? 24 : 28;
    }
    Row {
        id: spaces
        x: root.islandModulePad
        visible: root.widgetType === "workspaces"
        spacing: 0
        Repeater {
            model: root.widgetType === "workspaces" ? root.bar.workspaceIds : []
            BarButton {
                id: workspaceButton
                required property int modelData
                text: ""
                hoverStyle: Theme.barHoverStyle
                tooltip: "Workspace " + modelData + (root.bar.settings.data.workspace_names[String(modelData)] ? " · " + root.bar.settings.data.workspace_names[String(modelData)] : "") + " · " + DesktopState.clients.filter(w => w.workspace.id === modelData).length + " windows\nClick: switch · Right: options"
                tooltipBlocked: root.bar.ui.active.length > 0
                fontSize: root.bar.settings.data.bar_font_size
                fontFamily: root.workspaceStyle === "omarchy" ? Theme.mono : Theme.font
                foreground: {
                    const style = root.workspaceStyle;
                    if (style === "inverted" && workspaceButton.active)
                        return root.bar.surface;
                    if (workspaceButton.active && style === "omarchy")
                        return Theme.accent;
                    if (workspaceButton.active && ["pills", "greek", "kanji", "accent", "outline", "bracket", "grow", "carousel"].indexOf(style) >= 0)
                        return root.itemAccent;
                    return root.itemText;
                }
                accent: root.itemAccent
                implicitHeight: root.height
                implicitWidth: root.workspaceWidth(modelData)
                width: implicitWidth
                Behavior on width {
                    NumberAnimation {
                        duration: Motion.duration(180)
                        easing.type: Easing.OutCubic
                    }
                }
                active: root.bar.activeWorkspace === modelData
                quiet: true
                opacity: root.workspaceStyle === "omarchy" && !workspaceButton.active && !workspaceButton.occupied ? 0.55 : 1
                occupied: Hyprland.workspaces && Hyprland.workspaces.values.some(w => w.id === modelData && w.toplevels && w.toplevels.values.length > 0)
                background: Rectangle {
                    readonly property string localStyle: root.workspaceStyle
                    radius: localStyle === "pills" || localStyle === "inverted" || localStyle === "greek" || localStyle === "kanji" || localStyle === "outline" || localStyle === "grow" || localStyle === "carousel" || workspaceButton.hovered && (Theme.barHoverStyle === "pill" || Theme.barHoverStyle === "glow") ? height / 2 : Theme.smallRadius
                    color: {
                        if (workspaceButton.active) {
                            if (localStyle === "inverted")
                                return root.itemText;
                            if (localStyle === "pills" || localStyle === "greek" || localStyle === "kanji")
                                return Theme.accentFill(0.14);
                            if (localStyle === "outline")
                                return Theme.accentFill(0.045);
                            if (localStyle === "grow" || localStyle === "carousel")
                                return Theme.accentFill(0.12);
                        }
                        if (workspaceButton.hovered)
                            return Theme.barHoverFill(Theme.barHoverStyle);
                        return "transparent";
                    }
                    border.width: ((localStyle === "pills" || localStyle === "inverted") && !workspaceButton.active || localStyle === "outline" && workspaceButton.active) || workspaceButton.hovered && (Theme.barHoverStyle === "pill" || Theme.barHoverStyle === "glow") ? 1 : 0
                    border.color: localStyle === "outline" && workspaceButton.active ? Theme.accentFill(0.55) : workspaceButton.hovered && (Theme.barHoverStyle === "pill" || Theme.barHoverStyle === "glow") ? Theme.accentFill(0.38) : root.itemBorder
                    Behavior on color {
                        ColorAnimation {
                            duration: Motion.duration(90)
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: root.workspaceText(workspaceButton.modelData)
                        visible: text.length > 0
                        color: workspaceButton.foreground
                        font.family: root.workspaceStyle === "omarchy" ? Theme.mono : Theme.font
                        font.pixelSize: root.bar.settings.data.bar_font_size
                        font.weight: workspaceButton.active && root.workspaceStyle !== "omarchy" ? Font.DemiBold : Font.Normal
                        scale: workspaceButton.active && (root.workspaceStyle === "grow" || root.workspaceStyle === "carousel") ? 1.12 : 1
                        Behavior on scale {
                            NumberAnimation {
                                duration: Motion.duration(180)
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.2
                            }
                        }
                    }
                    Rectangle {
                        visible: root.workspaceStyle === "omarchy" && workspaceButton.active
                        anchors.centerIn: parent
                        width: Math.max(6, Math.round(root.bar.settings.data.bar_font_size * 0.7))
                        height: width
                        radius: width / 2
                        color: Theme.accent
                    }
                    Rectangle {
                        visible: root.workspaceStyle === "minimal" || root.workspaceStyle === "dots" || root.workspaceStyle === "underline" || root.workspaceStyle === "dashes" || root.workspaceStyle === "numbers" && (workspaceButton.active || workspaceButton.occupied)
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.workspaceStyle === "dots" || root.workspaceStyle === "minimal" ? (parent.height - height) / 2 : parent.height - height - 3
                        width: root.workspaceStyle === "minimal" ? (workspaceButton.active ? 16 : 4) : root.workspaceStyle === "underline" ? (workspaceButton.active ? 20 : 3) : root.workspaceStyle === "dots" ? (workspaceButton.active ? 16 : 6) : root.workspaceStyle === "dashes" ? (workspaceButton.active ? 18 : workspaceButton.occupied ? 10 : 4) : workspaceButton.active ? 12 : 3
                        height: root.workspaceStyle === "dots" ? 6 : root.workspaceStyle === "dashes" && !workspaceButton.active ? 2 : 3
                        radius: height / 2
                        color: workspaceButton.active ? root.itemText : workspaceButton.occupied ? root.itemSubtext : root.itemBorder
                        Behavior on width {
                            NumberAnimation {
                                duration: Motion.duration(140)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Rectangle {
                        visible: workspaceButton.hovered && !workspaceButton.active && Theme.barHoverStyle === "underline" && root.workspaceStyle !== "underline" && root.workspaceStyle !== "dashes"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 14
                        height: 2
                        radius: 1
                        color: Theme.accent
                    }
                    Rectangle {
                        visible: workspaceButton.hovered && !workspaceButton.active && Theme.barHoverStyle === "dot"
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 5
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 3
                        height: 3
                        radius: 1.5
                        color: Theme.accent
                    }
                }
                onClicked: Hyprland.dispatch('hl.dsp.focus({workspace="' + modelData + '"})')
                onRightClicked: root.bar.ui.context("workspaces", root.bar.screenName)
            }
        }
    }
    MouseArea {
        anchors.fill: spaces
        visible: root.widgetType === "workspaces"
        acceptedButtons: Qt.NoButton
        property double last: 0
        Accessible.role: Accessible.Button
        Accessible.name: "Switch workspaces"
        Accessible.description: "Scroll to move through workspaces"
        onWheel: event => {
            const now = Date.now();
            if (now - last > 180 && Math.abs(event.angleDelta.y) >= 30) {
                const ids = root.bar.workspaceIds;
                const i = ids.indexOf(root.bar.activeWorkspace);
                const next = ids[Math.max(0, Math.min(ids.length - 1, i + (event.angleDelta.y < 0 ? 1 : -1)))];
                Hyprland.dispatch('hl.dsp.focus({workspace="' + next + '"})');
                last = now;
            }
            event.accepted = true;
        }
    }
    Text {
        anchors.fill: parent
        anchors.leftMargin: root.islandModulePad
        anchors.rightMargin: root.islandModulePad
        verticalAlignment: Text.AlignVCenter
        visible: root.widgetType === "title"
        readonly property var client: Hyprland.activeToplevel ? DesktopState.clients.find(w => w.title === Hyprland.activeToplevel.title) : null
        text: root.options.titleMode === "app" ? (client ? client.class : "Desktop") : root.options.titleMode === "both" && client ? client.class + " · " + client.title : Hyprland.activeToplevel ? Hyprland.activeToplevel.title || "" : "Desktop"
        font.family: Theme.font
        font.pixelSize: root.bar.settings.data.bar_font_size
        color: root.itemSubtext
        elide: Text.ElideRight
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            Accessible.role: Accessible.Button
            Accessible.name: "Window title"
            Accessible.description: "Click to switch windows"
            onClicked: event => {
                if (event.button === Qt.RightButton)
                    root.bar.ui.context("title", root.bar.screenName);
                else
                    root.activate();
            }
        }
    }
    BarButton {
        id: button
        visible: root.widgetType !== "workspaces" && root.widgetType !== "title"
        implicitHeight: root.height
        width: root.width
        quiet: true
        hoverStyle: Theme.barHoverStyle
        leftPadding: 8 + root.islandModulePad
        rightPadding: 8 + root.islandModulePad
        text: root.label()
        leading: root.widgetType === "weather" ? WeatherState.icon || "…" : root.widgetType === "settings" ? "\ueb51" : ""
        symbol: root.widgetType === "clock" || root.widgetType === "weather" ? "" : root.widgetType === "dictation" ? "mic" : root.widgetType === "notifications" && NotificationState.dnd ? "notifications-off" : root.widgetType === "audio" ? (root.bar.sinkMuted ? "muted" : root.bar.sink && root.bar.sink.name.indexOf("bluez") >= 0 ? "headphones" : "audio") : root.widgetType === "network" ? (root.bar.wired ? "ethernet" : root.bar.activeWifi ? (root.bar.activeWifi.signalStrength < .34 ? "wifi-low" : root.bar.activeWifi.signalStrength < .67 ? "wifi-medium" : "network") : "offline") : root.widgetType === "bluetooth" ? (!Bluetooth.defaultAdapter || !Bluetooth.defaultAdapter.enabled ? "bluetooth-off" : root.bar.bluetoothCount > 0 ? "bluetooth-connected" : "bluetooth") : root.widgetType === "battery" && root.bar.charging ? "charging" : root.widgetType === "media" ? (root.bar.player ? (root.bar.player.isPlaying ? "pause" : "play") : "media") : root.widgetType === "display" ? "screen" : root.widgetType === "settings" ? "" : root.widgetType
        iconLevel: root.widgetType === "battery" ? root.bar.batteryPct / 100 : root.widgetType === "audio" ? root.bar.volume / 100 : 1
        fontSize: root.bar.settings.data.bar_font_size
        iconSize: root.bar.settings.data.bar_icon_size
        foreground: root.itemText
        accent: root.widgetType === "dictation" && DictationState.recording ? Theme.red : root.itemAccent
        fontFamily: root.widgetType === "clock" || root.widgetType === "weather" ? Theme.mono : Theme.font
        textLimit: root.widgetType === "clock" ? 600 : root.options.maxWidth
        tooltip: root.tooltip()
        tooltipBlocked: root.bar.ui.active.length > 0
        active: root.widgetType === "dictation" ? (DictationState.recording || DictationState.processing) : root.widgetType === "stage" ? root.bar.ui.stage : root.widgetType === "help" ? root.bar.ui.helpOpen : root.widgetType === "settings" ? (root.bar.ui.stage && root.bar.ui.stageTab === "system") : root.bar.ui.active === root.widgetType
        onScrolled: delta => {
            if (root.widgetType === "media" && root.bar.player && delta) {
                if (delta > 0) {
                    if (root.bar.player.canGoPrevious)
                        root.bar.player.previous();
                } else {
                    if (root.bar.player.canGoNext)
                        root.bar.player.next();
                }
            } else if (root.widgetType === "display" && delta)
                Quickshell.execDetached(["brightnessctl", "set", (delta > 0 ? "+" : "-") + "5%"]);
            else if (root.bar.sink && root.bar.sink.audio && delta)
                root.bar.sink.audio.volume = Math.max(0, Math.min(1, root.bar.sink.audio.volume + (delta > 0 ? 1 : -1) * (root.options.step || 5) / 100));
        }
        onHoveredChanged: if (hovered && (root.widgetType === "stage" || root.widgetType === "settings"))
            root.bar.ui.prewarmStage()
        onClicked: root.activate()
        onRightClicked: root.secondary()
        onMiddleClicked: {
            if (root.widgetType === "clock")
                root.cycleClock();
            else if (root.widgetType === "audio" && root.bar.sink && root.bar.sink.audio)
                root.bar.sink.audio.muted = !root.bar.sink.audio.muted;
            else if (root.widgetType === "notifications")
                NotificationState.toggle();
            else if (root.widgetType === "weather")
                WeatherState.refresh(true);
            else if (root.widgetType === "agent")
                AgentState.refreshUsage(true);
            else if (root.widgetType === "bluetooth") {
                const adapter = Bluetooth.defaultAdapter;
                if (adapter)
                    adapter.enabled = !adapter.enabled;
            } else if (root.widgetType === "battery")
                root.cycleBattery();
            else if (root.widgetType === "media" && root.bar.player && root.bar.player.canGoNext)
                root.bar.player.next();
        }
    }
    AnalogClock {
        visible: root.widgetType === "clock" && root.options.style === "analog"
        anchors.centerIn: parent
        width: root.height - 2
        height: width
        now: root.options.zone === "utc" ? new Date(root.bar.now.getTime() + root.bar.now.getTimezoneOffset() * 60000) : root.bar.now
        seconds: !!root.options.seconds
        foreground: root.itemText
        accentColor: root.itemAccent
        borderColor: root.itemBorder
        subtextColor: root.itemSubtext
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: 4
        height: 3
        radius: 2
        color: root.widgetType === "dictation" ? Theme.red : root.itemText
        visible: root.widgetType === "dictation" && DictationState.recording || root.widgetType === "terminal" && !!root.bar.monitorState && (root.bar.monitorState.specialWorkspace.name === "special:dropdown" || (!!root.bar.monitorState.activeWorkspace && DesktopState.clients.some(w => w.class === "rice-dropdown" && w.monitor === root.bar.monitorState.id && w.workspace.id === root.bar.monitorState.activeWorkspace.id)))
    }
    Column {
        visible: root.widgetType === "clock" && root.options.style === "stacked"
        anchors.centerIn: parent
        spacing: 0
        readonly property date now: root.options.zone === "utc" ? new Date(root.bar.now.getTime() + root.bar.now.getTimezoneOffset() * 60000) : root.bar.now
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(parent.now, (root.options.format24 === false ? "h:mm" : "HH:mm") + (root.options.seconds ? ":ss" : "") + (root.options.format24 === false ? " AP" : ""))
            font.family: Theme.mono
            font.pixelSize: root.bar.settings.data.bar_font_size
            color: root.itemText
        }
        Text {
            visible: !!root.options.showDate
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(parent.now, "ddd d MMM")
            font.family: Theme.font
            font.pixelSize: Theme.typeCaption
            color: root.itemSubtext
        }
    }
}
