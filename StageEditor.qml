import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "."
import "Schema.js" as Schema
import "SettingsIndex.js" as SettingsIndex

PanelWindow {
    id: root
    property var ui
    property var settings
    property var bar
    readonly property var barControls: barLoader.item
    readonly property var wallpaperPicker: wallpaperLoader.item
    property var stats
    property bool arranging: false
    property bool wallpaperPreview: false
    property string selectedWidget: ""
    property var draft: settings.data
    property string tab: ui.stageTab
    property string systemPage: ui.settingsPage
    property string query: ui.wallpaperQuery
    readonly property string status: settings.message
    readonly property var tabs: SettingsIndex.designTabs().concat([
        {
            id: "system",
            label: "Settings"
        }
    ])
    readonly property int tabIndex: tabs.findIndex(t => t.id === root.tab)
    Shortcut {
        sequence: "Ctrl+Tab"
        onActivated: root.stepTab(1)
    }
    Shortcut {
        sequence: "Ctrl+Shift+Tab"
        onActivated: root.stepTab(-1)
    }
    property int searchIndex: 0
    readonly property var searchResults: root.settingQuery.length ? SettingsIndex.search(root.settingQuery).slice(0, 6) : []
    property string lastTab: ""
    onTabChanged: {
        if (lastTab === "wallpaper" && wallpaperPicker) {
            ui.wallpaperScroll = wallpaperPicker.scrollPosition;
            ui.wallpaperCollection = collection;
        }
        lastTab = tab;
        searchIndex = 0;
        ui.stageTab = tab;
        if (tab === "wallpaper")
            WallpaperLibrary.refresh(false);
        if (tab === "system")
            ui.settingsPage = systemPage;
        if (tab === "widgets")
            WidgetCatalogue.refresh();
    }
    onSystemPageChanged: {
        ui.settingsPage = systemPage;
        if (systemLoader.item)
            systemLoader.item.page = systemPage;
    }
    onSettingQueryChanged: searchIndex = 0
    function gotoTab(index) {
        if (index >= 0 && index < tabs.length)
            root.tab = tabs[index].id;
    }
    function stepTab(delta) {
        const count = root.tabs.length;
        if (count === 0)
            return;
        root.gotoTab((Math.max(0, root.tabIndex) + delta + count) % count);
    }
    function chooseSearch(index) {
        const result = searchResults[index];
        if (!result)
            return;
        root.settingQuery = "";
        if (result.design)
            root.tab = result.id.slice(7);
        else {
            root.systemPage = result.id;
            root.tab = "system";
        }
    }
    readonly property bool closePending: false // Compatibility for shell status IPC.
    readonly property var walls: WallpaperLibrary.walls
    readonly property bool catalogueLoaded: WallpaperLibrary.loaded
    readonly property string libraryError: WallpaperLibrary.error
    property string settingQuery: ""
    property string collection: ui.wallpaperCollection
    readonly property int thumbnailItems: wallpaperPicker ? wallpaperPicker.thumbnailItems : 0
    readonly property bool dirty: settings.dirty
    readonly property string helper: Quickshell.env("RICE_STAGE_HELPER") || Paths.helper("rice-stage")
    readonly property var filteredWalls: wallpaperPicker ? wallpaperPicker.filteredWalls : []
    visible: ui.stage
    onVisibleChanged: if (visible)
        Qt.callLater(root.restartEntrance)
    screen: Quickshell.screens.find(s => s.name === root.ui.screen) || Quickshell.screens[0] || null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-stage"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    function restartEntrance() {
        if (!card)
            return;
        card.scale = 0.96;
        card.opacity = 0;
        enter.start();
        popIn.start();
        content.forceActiveFocus();
    }
    function clone(value) {
        return JSON.parse(JSON.stringify(value));
    }
    function fileUrl(path) {
        return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "";
    }
    function setValue(key, value) {
        settings.change(key, value);
    }
    readonly property string currentBarModule: barControls ? barControls.selected : ui.selectedBarModule
    readonly property string barSection: barControls ? barControls.section : "display"
    readonly property var barOptions: barControls ? barControls.options : ModuleSettings.options(ui.selectedBarModule, draft.bar_widget_settings)
    readonly property string currentWallpaper: wallpaperPicker ? wallpaperPicker.selectedPath : (draft.wallpaper || "")
    function stepWallpaper(delta) {
        if (wallpaperPicker)
            wallpaperPicker.step(delta, false);
    }
    function selectBarModule(id) {
        ui.selectedBarModule = id;
        tab = "bar";
        if (barControls)
            Qt.callLater(function () {
                barControls.mode = "buttons";
                barControls.section = "display";
            });
    }
    function previewBar(section) {
        tab = "bar";
        const apply = () => {
            if (!barControls) {
                Qt.callLater(apply);
                return;
            }
            if (section === "appearance") {
                barControls.mode = "appearance";
                barControls.advancedAppearance = true;
            } else if (section === "arrange")
                barControls.arranging = true;
            else {
                barControls.mode = "buttons";
                barControls.section = section;
            }
        };
        Qt.callLater(apply);
    }
    function removeBarModule(id) {
        tab = "bar";
        const run = () => {
            if (!barControls) {
                Qt.callLater(run);
                return;
            }
            barControls.remove(id);
        };
        Qt.callLater(run);
    }
    function chooseWallpaper(path, apply) {
        tab = "wallpaper";
        const run = () => {
            if (!wallpaperPicker) {
                Qt.callLater(run);
                return;
            }
            wallpaperPicker.choose(path, apply);
        };
        Qt.callLater(run);
    }
    function setWallpaperGlobal(path) {
        settings.patch({
            wallpaper: path,
            wallpaper_outputs: ({})
        });
    }
    function setWallpaperFor(screen, path) {
        if (!screen || screen === "*") {
            root.setWallpaperGlobal(path);
            return;
        }
        const outputs = Object.assign({}, settings.data.wallpaper_outputs || ({}));
        outputs[screen] = path;
        settings.patch({
            wallpaper_outputs: outputs
        });
    }
    function refreshWallpapers(thumbnails) {
        WallpaperLibrary.refresh(true);
        if (thumbnails)
            WallpaperLibrary.generateThumbnails();
    }
    function revert() {
        settings.undo();
    }
    function resetSection() {
        if (tab === "bar") {
            if (!barControls)
                return;
            if (barControls.mode === "buttons") {
                barControls.resetSelected();
                return;
            }
        }
        const patterns = {
            wallpaper: /^wallpaper_(duration|animation|fit|thumbnail_size|sort|apply_mode)$/,
            colours: /^theme_/,
            look: /^(gaps_|border_size|rounding|opacity|inactive_opacity|panel_opacity|blur|shadows|edge_drawers|glass_blur)/,
            bar: /^bar_/,
            drawers: /^(edge_drawers|edge_drawer_|glass_blur)/,
            styles: /^(ui_font_|mono_font_|calendar_)/,
            launcher: /^launcher_/,
            widgets: /^(desktop_|monitor_interval)/,
            animations: /^(animat|window_animation|workspace_animation)/
        };
        const pattern = patterns[tab];
        if (!pattern)
            return;
        const patch = {};
        Object.keys(settings.defaults).forEach(k => {
            if (pattern.test(k) && !(tab === "bar" && ["bar_layout", "bar_widget_settings", "bar_modules", "bar_title"].indexOf(k) >= 0))
                patch[k] = clone(settings.defaults[k]);
        });
        if (tab === "styles") {
            const options = clone(settings.data.bar_widget_settings);
            options.workspaces.style = settings.defaults.bar_widget_settings.workspaces.style;
            options.clock.style = settings.defaults.bar_widget_settings.clock.style;
            patch.bar_widget_settings = options;
        }
        settings.patch(patch);
    }
    function restoreDefaults() {
        const next = clone(draft);
        Object.keys(settings.defaults).forEach(key => {
            if (/^(bar_|desktop_|animat|theme_|ui_font_|mono_font_|launcher_|calendar_|edge_drawer)/.test(key) || ["gaps_in", "gaps_out", "border_size", "rounding", "opacity", "inactive_opacity", "panel_opacity", "edge_drawers", "glass_blur", "blur", "blur_size", "blur_passes", "shadows", "monitor_interval"].indexOf(key) >= 0)
                next[key] = clone(settings.defaults[key]);
        });
        settings.patch(next);
    }
    function requestClose() {
        // Live-apply: pending writes are flushed and persist in the background.
        // A failed write is surfaced in the footer, retried, and notified.
        arranging = false;
        settings.flush();
        ui.stage = false;
        return true;
    }
    function addDesktop(type, entry) {
        const item = Schema.newDesktop(type);
        item.monitor = ui.screen || "";
        if (entry) {
            item.settings.ryokuId = entry.id;
            item.settings.background = "transparent";
            item.width = entry.width;
            item.height = entry.height;
        }
        item.x = Math.min(.8, .06 + (draft.desktop_widgets.length % 4) * .2);
        item.y = Math.min(.8, .08 + Math.floor(draft.desktop_widgets.length / 4) * .18);
        setValue("desktop_widgets", draft.desktop_widgets.concat([item]));
        selectedWidget = item.id;
    }
    function removeDesktop(id) {
        setValue("desktop_widgets", draft.desktop_widgets.filter(w => w.id !== id));
        if (selectedWidget === id)
            selectedWidget = "";
    }
    function updateDesktop(id, patch) {
        setValue("desktop_widgets", draft.desktop_widgets.map(w => w.id === id ? Object.assign({}, w, patch) : w));
    }
    function desktopValue(key, value) {
        updateDesktop(selectedWidget, {
            [key]: value
        });
    }
    function desktopOption(key, value) {
        const item = draft.desktop_widgets.find(w => w.id === selectedWidget);
        if (item)
            updateDesktop(selectedWidget, {
                settings: Object.assign({}, item.settings, {
                    [key]: value
                })
            });
    }
    function placeDesktop(id, x, y) {
        updateDesktop(id, {
            x: Math.max(0, Math.min(1, x)),
            y: Math.max(0, Math.min(1, y))
        });
    }
    function sizeDesktop(id, width, height, x, y) {
        updateDesktop(id, {
            width: Math.round(width),
            height: Math.round(height),
            x: Math.max(0, Math.min(1, x)),
            y: Math.max(0, Math.min(1, y))
        });
    }
    function apply() {
        settings.flush();
    }
    Connections {
        target: WallpaperLibrary
        function onLoadedChanged() {
            if (WallpaperLibrary.loaded && root.wallpaperPicker)
                root.wallpaperPicker.restoreScroll();
        }
    }
    Component.onCompleted: {
        ui.stageEditor = root;
        if (ui.selectedDesktopWidget) {
            tab = "widgets";
            selectedWidget = ui.selectedDesktopWidget;
            if (ui.desktopArrangeRequested)
                arranging = true;
            ui.selectedDesktopWidget = "";
            ui.desktopArrangeRequested = false;
        }
        if (tab === "wallpaper")
            WallpaperLibrary.refresh(false);
        content.forceActiveFocus();
        enter.start();
        popIn.start();
    }
    Component.onDestruction: {
        ui.stageTab = tab;
        ui.wallpaperQuery = query;
        if (wallpaperPicker) {
            ui.wallpaperScroll = wallpaperPicker.scrollPosition;
            ui.wallpaperCollection = collection;
        }
        if (ui.stageEditor === root)
            ui.stageEditor = null;
    }
    Rectangle {
        anchors.fill: parent
        color: root.arranging ? "transparent" : Theme.scrim
        MouseArea {
            anchors.fill: parent
            onClicked: if (root.wallpaperPreview)
                root.wallpaperPreview = false
            else if (root.arranging)
                root.selectedWidget = ""
            else
                root.requestClose()
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: root.wallpaperPreview
        color: "black"
        Image {
            anchors.fill: parent
            source: root.wallpaperPreview ? root.fileUrl(wallpaperPicker ? wallpaperPicker.selectedPath : "") : ""
            asynchronous: true
            fillMode: root.draft.wallpaper_fit === "fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            sourceSize.width: root.width
            sourceSize.height: root.height
        }
    }
    FocusScope {
        id: content
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (root.wallpaperPreview)
                root.wallpaperPreview = false;
            else if (root.settingQuery.length)
                root.settingQuery = "";
            else if (root.arranging)
                root.arranging = false;
            else
                root.requestClose();
        }
        Keys.onPressed: event => {
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_F) {
                if (root.tab === "wallpaper" && wallpaperPicker)
                    wallpaperPicker.focusSearch();
                else
                    settingsSearch.forceActiveFocus();
                event.accepted = true;
            }
            if ((event.modifiers & Qt.ControlModifier) && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                root.gotoTab(event.key - Qt.Key_1);
                event.accepted = true;
            }
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Tab) {
                const n = root.tabs.length;
                root.gotoTab(((root.tabIndex < 0 ? 0 : root.tabIndex) + ((event.modifiers & Qt.ShiftModifier) ? -1 : 1) + n) % n);
                event.accepted = true;
            }
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Z) {
                root.settings.undo();
                event.accepted = true;
            }
            if (root.wallpaperPreview && (event.key === Qt.Key_Left || event.key === Qt.Key_Right)) {
                root.stepWallpaper(event.key === Qt.Key_Right ? 1 : -1);
                event.accepted = true;
            }
            if (root.wallpaperPreview && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                if (wallpaperPicker)
                    wallpaperPicker.applySelection();
                event.accepted = true;
            }
            if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                root.apply();
                event.accepted = true;
            }
        }
        Rectangle {
            id: card
            visible: !root.arranging && !root.wallpaperPreview
            width: Math.min(1040, parent.width - 48)
            height: Math.min(740, parent.height - 64)
            x: (parent.width - width) / 2
            y: (parent.height - height) / 2 + (1 - opacity) * 12
            radius: Theme.windowRadius
            color: Theme.card
            border.width: 1
            border.color: Theme.hairlineStrong
            opacity: 0
            scale: 0.96
            NumberAnimation {
                id: enter
                target: card
                property: "opacity"
                from: 0
                to: 1
                duration: Motion.duration(150)
            }
            NumberAnimation {
                id: popIn
                target: card
                property: "scale"
                from: 0.96
                to: 1
                duration: Motion.duration(190)
                easing.type: Easing.OutBack
                easing.overshoot: 1.06
            }
            Rectangle {
                anchors.fill: parent
                radius: card.radius
                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, Theme.isLight ? 0.025 : 0.045)
                    }
                    GradientStop {
                        position: 0.3
                        color: "transparent"
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                onPressed: event => event.accepted = true
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16
                RowLayout {
                    Layout.fillWidth: true
                    Column {
                        spacing: 4
                        Text {
                            text: "Stage & Settings"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.typeHero
                            font.weight: Font.DemiBold
                        }
                        BodyText {
                            text: "Design and system settings in one place · Live changes · Ctrl+F to find anything"
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Field {
                        id: settingsSearch
                        Layout.preferredWidth: 220
                        placeholderText: "Find a setting…"
                        Accessible.name: "Find a Stage setting"
                        text: root.settingQuery
                        onTextEdited: root.settingQuery = text
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Down) {
                                root.searchIndex = Math.min(root.searchResults.length - 1, root.searchIndex + 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up) {
                                root.searchIndex = Math.max(0, root.searchIndex - 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.chooseSearch(root.searchIndex);
                                event.accepted = true;
                            }
                        }
                    }
                    ActionButton {
                        text: "Settings"
                        symbol: "settings"
                        primary: root.tab === "system"
                        onClicked: root.tab = "system"
                    }
                    ActionButton {
                        symbol: "close"
                        tooltip: "Close · Escape"
                        onClicked: root.requestClose()
                    }
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    Row {
                        id: tabRow
                        anchors.left: parent.left
                        anchors.top: parent.top
                        height: 34
                        spacing: 2
                        Repeater {
                            model: root.tabs
                            Item {
                                id: tabItem
                                required property var modelData
                                required property int index
                                width: tabLabel.implicitWidth + 26
                                height: parent.height
                                activeFocusOnTab: true
                                Keys.onLeftPressed: root.gotoTab(tabItem.index - 1)
                                Keys.onRightPressed: root.gotoTab(tabItem.index + 1)
                                Keys.onReturnPressed: root.tab = tabItem.modelData.id
                                Keys.onSpacePressed: root.tab = tabItem.modelData.id
                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.smallRadius
                                    color: root.tab === tabItem.modelData.id ? Theme.accentFill(0.13) : tabMouse.containsMouse ? Theme.accentFill(0.08) : "transparent"
                                    border.width: tabItem.activeFocus ? 1 : 0
                                    border.color: Theme.accent
                                    Behavior on color {
                                        ColorAnimation {
                                            duration: Motion.duration(90)
                                        }
                                    }
                                }
                                Text {
                                    id: tabLabel
                                    anchors.centerIn: parent
                                    text: tabItem.modelData.label
                                    color: root.tab === tabItem.modelData.id ? Theme.accent : tabMouse.containsMouse ? Theme.text : Theme.subtext
                                    font.family: Theme.font
                                    font.pixelSize: Theme.typeBody
                                    font.weight: root.tab === tabItem.modelData.id ? Font.DemiBold : Font.Normal
                                }
                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.tab = tabItem.modelData.id
                                }
                            }
                        }
                    }
                    Rectangle {
                        id: tabIndicator
                        readonly property var activeItem: root.tabIndex >= 0 && tabRow.children.length > root.tabIndex ? tabRow.children[root.tabIndex] : null
                        x: activeItem ? tabRow.x + activeItem.x : 0
                        width: activeItem ? activeItem.width : 0
                        height: 2
                        radius: 1
                        color: Theme.accent
                        anchors.bottom: parent.bottom
                        Behavior on x {
                            NumberAnimation {
                                duration: Motion.duration(180)
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on width {
                            NumberAnimation {
                                duration: Motion.duration(180)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.ink(0.10)
                    }
                }
                Column {
                    visible: root.settingQuery.length > 0
                    Layout.fillWidth: true
                    spacing: 2
                    Repeater {
                        model: root.searchResults
                        MenuRow {
                            required property var modelData
                            required property int index
                            width: parent.width
                            text: modelData.label
                            active: index === root.searchIndex
                            onClicked: root.chooseSearch(index)
                            onHoveredChanged: if (hovered)
                                root.searchIndex = index
                        }
                    }
                    BodyText {
                        visible: root.searchResults.length === 0
                        text: "No matching settings. Try bar, wallpaper, clock, launcher or audio."
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 22
                    enabled: true
                    Column {
                        Layout.preferredWidth: 230
                        Layout.alignment: Qt.AlignTop
                        visible: card.width >= 980 && ["look", "colours", "bar", "styles", "launcher", "animations"].indexOf(root.tab) >= 0
                        spacing: 14
                        SectionHeader {
                            text: "Desktop preview"
                        }
                        ClippingRectangle {
                            width: 230
                            height: 154
                            radius: 10
                            color: Theme.bg
                            Image {
                                anchors.fill: parent
                                source: root.fileUrl(root.draft.wallpaper)
                                sourceSize.width: 460
                                sourceSize.height: 308
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                            }
                            Rectangle {
                                visible: root.draft.bar_visible
                                x: root.draft.bar_style === "solid" ? 0 : 6
                                y: root.draft.bar_style === "solid" ? (root.draft.bar_position === "bottom" ? parent.height - height : 0) : (root.draft.bar_position === "bottom" ? parent.height - height - 6 : 6)
                                width: parent.width - x * 2
                                height: root.draft.bar_density === "compact" ? 12 : 17
                                radius: root.draft.bar_style === "solid" ? 0 : Math.min(height / 2, (root.draft.bar_link_windows ? root.draft.rounding : root.draft.bar_radius) / 3)
                                color: root.draft.bar_style === "islands" ? "transparent" : Theme.panel
                                Row {
                                    anchors.fill: parent
                                    spacing: parent.width * .08
                                    visible: root.draft.bar_style === "islands"
                                    Repeater {
                                        model: 3
                                        Rectangle {
                                            width: (parent.width - parent.spacing * 2) / 3
                                            height: parent.height
                                            radius: Math.min(height / 2, (root.draft.bar_link_windows ? root.draft.rounding : root.draft.bar_radius) / 3)
                                            color: Theme.panel
                                        }
                                    }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: "12:30"
                                    color: Theme.text
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.typeTiny
                                }
                            }
                            Rectangle {
                                x: 8 + root.draft.gaps_out / 5
                                y: root.draft.bar_visible && root.draft.bar_position === "top" ? 30 : 12
                                width: parent.width / 2 - x - root.draft.gaps_in / 5
                                height: parent.height - y - 12
                                radius: Math.min(12, root.draft.rounding / 2)
                                color: Theme.panel
                                opacity: root.draft.opacity
                                border.width: root.draft.border_size > 0 ? Math.max(1, root.draft.border_size / 2) : 0
                                border.color: Theme.accent
                                Column {
                                    x: 10
                                    y: 12
                                    spacing: 7
                                    Repeater {
                                        model: 5
                                        Rectangle {
                                            required property int index
                                            width: index % 2 ? 42 : 62
                                            height: 3
                                            radius: 2
                                            color: index === 0 ? Theme.accent : Theme.border
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                x: parent.width / 2 + root.draft.gaps_in / 5
                                y: root.draft.bar_visible && root.draft.bar_position === "top" ? 30 : 12
                                width: parent.width - x - 8 - root.draft.gaps_out / 5
                                height: parent.height - y - 12
                                radius: Math.min(12, root.draft.rounding / 2)
                                color: Theme.panel
                                opacity: root.draft.inactive_opacity
                                border.width: root.draft.border_size > 0 ? 1 : 0
                                border.color: Theme.border
                            }
                        }
                        Text {
                            width: parent.width
                            text: root.draft.wallpaper ? root.draft.wallpaper.split("/").pop().replace(/_/g, " ") : "No wallpaper selected"
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeBody
                        }
                        Row {
                            visible: root.tab === "colours"
                            spacing: 5
                            Repeater {
                                model: ["accent", "tertiary", "panel", "surface", "text"]
                                Rectangle {
                                    required property string modelData
                                    width: 40
                                    height: 20
                                    radius: 5
                                    color: Theme[modelData]
                                    border.width: 1
                                    border.color: Theme.ink(0.14)
                                }
                            }
                        }
                        BodyText {
                            visible: root.tab === "bar"
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: (root.draft.bar_style === "solid" ? "Solid bar" : root.draft.bar_style === "islands" ? "Island bar" : "Floating bar") + " · " + root.draft.bar_position + " · " + root.draft.bar_height + " px"
                        }
                        BodyText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Live settings · Your desktop updates as you edit."
                        }
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Theme.ink(0.10)
                        }
                        BodyText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Open Stage any time with Super+Shift+S, even when the bar is hidden."
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Loader {
                            id: wallpaperLoader
                            anchors.fill: parent
                            active: root.tab === "wallpaper"
                            asynchronous: true
                            onLoaded: if (item && root.catalogueLoaded)
                                item.restoreScroll()
                            sourceComponent: Component {
                                WallpaperPicker {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            id: lookLoader
                            anchors.fill: parent
                            active: root.tab === "look"
                            asynchronous: true
                            sourceComponent: Component {
                                WindowLookPage {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            id: systemLoader
                            anchors.fill: parent
                            active: root.tab === "system"
                            asynchronous: true
                            sourceComponent: Component {
                                SystemSettings {
                                    anchors.fill: parent
                                    ui: root.ui
                                    settings: root.settings
                                    bar: root.bar
                                    stats: root.stats
                                    page: root.systemPage
                                    onPageChanged: root.systemPage = page
                                    onCloseRequested: root.requestClose()
                                    onDesignRequested: root.tab = "wallpaper"
                                }
                            }
                        }
                        Loader {
                            id: barLoader
                            anchors.fill: parent
                            active: root.tab === "bar"
                            asynchronous: true
                            sourceComponent: Component {
                                BarSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            id: drawerLoader
                            anchors.fill: parent
                            active: root.tab === "drawers"
                            asynchronous: true
                            sourceComponent: Component {
                                EdgeDrawerSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.tab === "widgets"
                            asynchronous: true
                            sourceComponent: Component {
                                DesktopSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.tab === "animations"
                            asynchronous: true
                            sourceComponent: Component {
                                AnimationSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.tab === "colours"
                            asynchronous: true
                            sourceComponent: Component {
                                ColourSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.tab === "styles"
                            asynchronous: true
                            sourceComponent: Component {
                                StyleSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.tab === "launcher"
                            asynchronous: true
                            sourceComponent: Component {
                                LauncherSettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                        Loader {
                            anchors.fill: parent
                            active: root.tab === "history"
                            asynchronous: true
                            sourceComponent: Component {
                                HistorySettings {
                                    anchors.fill: parent
                                    editor: root
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.ink(0.10)
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Item {
                        Layout.fillWidth: true
                        Layout.maximumWidth: card.width - 360
                        implicitHeight: statusText.implicitHeight
                        Rectangle {
                            id: statusDot
                            width: 7
                            height: 7
                            radius: 4
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.settings.error ? Theme.red : root.settings.busy ? Theme.yellow : Theme.green
                        }
                        Text {
                            id: statusText
                            anchors.left: statusDot.right
                            anchors.leftMargin: 8
                            anchors.right: parent.right
                            text: root.settings.error ? root.settings.error : root.settings.busy ? "Saving…" : "Saved"
                            color: root.settings.error ? Theme.red : Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCompact
                            wrapMode: Text.WordWrap
                        }
                    }
                    ActionButton {
                        text: root.tab === "bar" && barControls ? (barControls.mode === "buttons" ? "Reset selected button" : "Reset bar appearance") : "Reset page"
                        visible: root.tab !== "history" && root.tab !== "system"
                        onClicked: root.resetSection()
                    }
                    ActionButton {
                        text: "Undo"
                        enabled: root.settings.canUndo
                        onClicked: root.revert()
                    }
                    ActionButton {
                        text: "Discard unsaved"
                        visible: root.settings.hasPending
                        tooltip: "Revert to the last saved settings"
                        onClicked: root.settings.discard()
                    }
                    ActionButton {
                        text: "Retry"
                        visible: root.settings.error.length > 0
                        onClicked: root.settings.retry()
                    }
                    ActionButton {
                        text: "Close"
                        primary: true
                        onClicked: root.requestClose()
                    }
                }
            }
        }
        Loader {
            anchors.fill: parent
            active: root.arranging
            sourceComponent: Component {
                DesktopArrange {
                    editor: root
                    stats: root.stats
                }
            }
        }
        Rectangle {
            visible: root.wallpaperPreview
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 32
            anchors.horizontalCenter: parent.horizontalCenter
            width: previewButtons.implicitWidth + 24
            height: 60
            radius: Theme.windowRadius
            color: Theme.panel
            Row {
                id: previewButtons
                anchors.centerIn: parent
                spacing: 10
                ActionButton {
                    text: "Previous"
                    onClicked: root.stepWallpaper(-1)
                }
                ActionButton {
                    text: "Next"
                    onClicked: root.stepWallpaper(1)
                }
                ActionButton {
                    text: wallpaperPicker && wallpaperPicker.selectedPath === root.draft.wallpaper ? "Current wallpaper" : "Apply wallpaper"
                    primary: true
                    enabled: !!wallpaperPicker && !!wallpaperPicker.selectedPath && wallpaperPicker.selectedPath !== root.draft.wallpaper
                    onClicked: if (wallpaperPicker)
                        wallpaperPicker.applySelection()
                }
                ActionButton {
                    text: "Back to wallpapers · Esc"
                    onClicked: root.wallpaperPreview = false
                }
            }
        }
    }
}
