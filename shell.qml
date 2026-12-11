import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Io
import "."
import "drawers"
import "SettingsIndex.js" as SettingsIndex

ShellRoot {
    id: root

    UiState {
        id: uiState
    }
    WallpaperOutputs {}
    // Low-battery profile ownership is maintained by rice-power-policy.service.
    property bool stageCached: false
    Connections {
        target: uiState
        function onStageChanged() {
            if (uiState.stage) {
                root.stageCached = true;
                stageCacheTimer.stop();
            } else
                stageCacheTimer.restart();
        }
    }
    Timer {
        id: stageCacheTimer
        interval: 20000
        onTriggered: root.stageCached = false
    }
    // "Auto" night light follows sunrise/sunset. The helper owns the solar
    // math; a minute tick is enough to catch the twice-daily transitions.
    Timer {
        interval: 60000
        repeat: true
        running: SettingsStore.data.nightlight_mode === "auto" && Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        triggeredOnStart: true
        onTriggered: Quickshell.execDetached([Paths.helper("rice-nightlight"), "auto-tick"])
    }
    readonly property bool systemInLayout: SettingsStore.data.bar_visible && ModuleSettings.options("system", SettingsStore.data.bar_widget_settings).visibility !== "overflow" && SettingsStore.data.bar_layout.left.concat(SettingsStore.data.bar_layout.center, SettingsStore.data.bar_layout.right).indexOf("system") >= 0
    readonly property bool systemOnDesktop: SettingsStore.data.desktop_visible && SettingsStore.data.desktop_widgets.some(w => w.type === "system")
    readonly property bool systemPageOpen: uiState.active === "system" || (uiState.stage && uiState.stageTab === "system" && uiState.settingsPage === "about") || uiState.drawer === "power"
    readonly property bool systemEditorOpen: uiState.stage && !!uiState.stageEditor && uiState.stageEditor.draft.desktop_widgets.some(w => w.type === "system")
    readonly property bool statsWanted: root.systemInLayout || root.systemOnDesktop || root.systemPageOpen || root.systemEditorOpen || uiState.drawer === "settings"
    Binding {
        target: SessionActivity
        property: "enabled"
        value: root.statsWanted || (SettingsStore.data.desktop_visible && SettingsStore.data.desktop_widgets.length > 0) || uiState.stage
    }
    readonly property bool weatherWanted: SettingsStore.data.bar_layout.left.concat(SettingsStore.data.bar_layout.center, SettingsStore.data.bar_layout.right).indexOf("weather") >= 0 || uiState.active === "weather"
    Binding {
        target: WeatherState
        property: "active"
        value: root.weatherWanted
    }
    SystemStats {
        id: systemStats
        interval: SettingsStore.data.monitor_interval
        active: root.statsWanted && SessionActivity.active
    }
    PwObjectTracker {
        objects: [DesktopStatus.sink, DesktopStatus.source].filter(Boolean)
    }
    // One OSD for the whole shell, on the focused output, instead of one per bar.
    VolumeFeedback {
        id: volumeFeedback
        screen: root.activeScreen
        value: DesktopStatus.volume
        muted: DesktopStatus.sinkMuted
    }
    Timer {
        id: volumeWarm
        running: true
        interval: 1200
    }
    readonly property var activeScreen: Quickshell.screens.find(s => s.name === root.focusedScreen()) || root.primaryScreen
    function revealVolume() {
        if (volumeWarm.running || !DesktopStatus.sink || uiState.active === "audio" || uiState.stage)
            return;
        volumeFeedback.reveal();
    }
    Connections {
        target: DesktopStatus
        function onVolumeChanged() {
            root.revealVolume();
        }
        function onSinkMutedChanged() {
            root.revealVolume();
        }
    }
    function updateMotion() {
        Motion.enabled = SettingsStore.data.animations_enabled && SettingsStore.data.animate_ui;
        Motion.scale = SettingsStore.data.animation_duration / 160;
    }
    Component.onCompleted: updateMotion()
    Connections {
        target: SettingsStore
        function onDataChanged() {
            root.updateMotion();
        }
    }

    Bar {
        id: mainBar
        screenInfo: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        ui: uiState
        settings: SettingsStore
        stats: systemStats
    }
    Variants {
        model: SettingsStore.data.bar_all_monitors ? Quickshell.screens.slice(1) : []
        Bar {
            required property var modelData
            screenInfo: modelData
            ui: uiState
            settings: SettingsStore
            stats: systemStats
        }
    }

    readonly property var primaryScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property real barTopSpace: SettingsStore.data.bar_visible && SettingsStore.data.bar_position !== "bottom" ? mainBar.height + mainBar.margins.top + 8 : 10
    readonly property real barBottomSpace: SettingsStore.data.bar_visible && SettingsStore.data.bar_position === "bottom" ? mainBar.height + mainBar.margins.bottom + 8 : 8

    EdgeDrawer {
        id: settingsDrawer
        ui: uiState
        drawerId: "settings"
        edge: "left"
        screenInfo: root.primaryScreen
        drawerEnabled: SettingsStore.data.edge_drawers !== false && SettingsStore.data.edge_drawer_settings !== false
        openDelay: SettingsStore.data.edge_drawer_delay
        motionScale: SettingsStore.data.edge_drawer_motion
        showHandle: SettingsStore.data.edge_drawer_handles !== false
        topInset: root.barTopSpace
        bottomInset: root.barBottomSpace
        thickness: SettingsStore.data.edge_drawer_width || 356
        handleSymbol: "settings"
        handleLabel: "Quick settings"
        content: quickSettingsContent
    }
    EdgeDrawer {
        id: mediaDrawer
        ui: uiState
        drawerId: "media"
        edge: "bottom"
        screenInfo: root.primaryScreen
        drawerEnabled: SettingsStore.data.edge_drawers !== false && SettingsStore.data.edge_drawer_media !== false
        openDelay: SettingsStore.data.edge_drawer_delay
        motionScale: SettingsStore.data.edge_drawer_motion
        showHandle: SettingsStore.data.edge_drawer_handles !== false
        topInset: root.barTopSpace
        bottomInset: SettingsStore.data.bar_visible && SettingsStore.data.bar_position === "bottom" ? root.barBottomSpace : 0
        thickness: SettingsStore.data.edge_drawer_media_height || 272
        handleSymbol: "media"
        handleLabel: "Now playing"
        content: mediaDrawerContent
    }
    EdgeDrawer {
        id: powerDrawer
        ui: uiState
        drawerId: "power"
        edge: "right"
        screenInfo: root.primaryScreen
        drawerEnabled: SettingsStore.data.edge_drawers !== false && SettingsStore.data.edge_drawer_power !== false
        openDelay: SettingsStore.data.edge_drawer_delay
        motionScale: SettingsStore.data.edge_drawer_motion
        showHandle: SettingsStore.data.edge_drawer_handles !== false
        topInset: root.barTopSpace
        bottomInset: root.barBottomSpace
        thickness: SettingsStore.data.edge_drawer_width || 356
        handleSymbol: "power"
        handleLabel: "Power"
        content: powerDrawerContent
    }

    Component {
        id: quickSettingsContent
        QuickSettingsDrawer {
            ui: uiState
            settings: SettingsStore
            bar: mainBar
            stats: systemStats
        }
    }
    Component {
        id: mediaDrawerContent
        MediaDrawer {
            ui: uiState
            settings: SettingsStore
            player: mainBar.player
            sink: mainBar.sink
        }
    }
    Component {
        id: powerDrawerContent
        PowerDrawer {
            ui: uiState
            settings: SettingsStore
            stats: systemStats
        }
    }

    LazyLoader {
        id: stageLoader
        active: uiState.stage || root.stageCached
        loading: uiState.stagePrewarm && !root.stageCached && !uiState.stage
        component: StageEditor {
            ui: uiState
            settings: SettingsStore
            stats: systemStats
            bar: mainBar
        }
    }
    LazyLoader {
        id: wallpaperChooserLoader
        active: uiState.wallpaperPickerOpen
        component: WallpaperChooser {
            ui: uiState
            settings: SettingsStore
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: Component {
            LazyLoader {
                required property var modelData
                active: SettingsStore.data.desktop_visible && SettingsStore.data.desktop_widgets.length > 0
                component: DesktopWidgets {
                    screenInfo: modelData
                    settings: SettingsStore
                    stats: systemStats
                    bar: mainBar
                    ui: uiState
                }
            }
        }
    }
    LazyLoader {
        active: uiState.desktopWidgetEditing.length > 0
        component: DesktopWidgetEditor {
            settings: SettingsStore
            stats: systemStats
            ui: uiState
        }
    }
    LazyLoader {
        active: uiState.helpOpen
        component: ShortcutsWindow {
            ui: uiState
        }
    }

    property bool launcherPrewarm: false
    Timer {
        interval: 1800
        running: true
        repeat: false
        onTriggered: if (SettingsStore.data.launcher_prewarm !== false && SettingsStore.data.launcher_backend !== "fuzzel")
            root.launcherPrewarm = true
    }
    LazyLoader {
        id: launcherLoader
        active: uiState.launcherOpen || (root.launcherPrewarm && SettingsStore.data.launcher_backend !== "fuzzel")
        component: Launcher {
            ui: uiState
            settings: SettingsStore
        }
    }

    function focusedScreen(): string {
        if (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name)
            return Hyprland.focusedMonitor.name;
        return Quickshell.screens.length > 0 ? (Quickshell.screens[0].name || "") : "";
    }

    IpcHandler {
        target: "rice"

        function stage(): void {
            uiState.toggleStage();
        }
        function wallpapers(): void {
            uiState.toggleWallpapers();
        }

        function open(id: string): void {
            const screen = root.focusedScreen();
            uiState.open(id, screen);
        }

        function power(): void {
            const screen = root.focusedScreen();
            uiState.open("power", screen);
        }

        function bluetooth(): void {
            const screen = root.focusedScreen();
            uiState.open("bluetooth", screen);
        }
        function shortcuts(): void {
            uiState.toggleHelp();
        }
        function notificationStatus(): string {
            return JSON.stringify({
                available: NotificationState.available,
                count: NotificationState.count,
                dnd: NotificationState.dnd,
                recent: NotificationState.recent
            });
        }
        function launcher(): void {
            uiState.toggleLauncher("");
        }
        function launcherMode(mode: string): void {
            uiState.toggleLauncher(mode);
        }
        function launcherClose(): void {
            uiState.closeLauncher();
        }
        function launcherClearHistory(): void {
            if (launcherLoader.item)
                launcherLoader.item.clearHistory();
            else
                Quickshell.execDetached(["rm", "-f", Paths.statePath("launcher-usage.json")]);
        }
        function launcherStatus(): string {
            return JSON.stringify({
                open: uiState.launcherOpen,
                screen: uiState.launcherScreen,
                mode: launcherLoader.item ? launcherLoader.item.state.mode : uiState.launcherMode,
                loaded: launcherLoader.item !== null,
                backend: SettingsStore.data.launcher_backend || "native",
                results: launcherLoader.item ? launcherLoader.item.state.results.length : 0,
                stateMode: launcherLoader.item ? launcherLoader.item.state.mode : ""
            });
        }
        function previewLauncherState(): string {
            if (Quickshell.env("RICE_STAGE_PREVIEW") !== "1" || !launcherLoader.item)
                return "{}";
            const state = launcherLoader.item.state;
            return JSON.stringify({
                mode: state.mode,
                text: state.searchText,
                files: state.fileRows.length,
                dirs: state.dirRows.length,
                pending: state.pendingFileText,
                loading: state.filesLoading,
                error: state.fileError,
                home: state.home
            });
        }
        function previewLauncher(value: string, mode: string): string {
            if (Quickshell.env("RICE_STAGE_PREVIEW") !== "1" || !launcherLoader.item)
                return "{}";
            const item = launcherLoader.item;
            if (mode.length > 0)
                item.setScope(mode);
            item.setQuery(value);
            return JSON.stringify({
                mode: item.state.mode,
                results: item.state.results.length,
                current: item.state.currentRow ? item.state.currentRow.key : ""
            });
        }
        function editWidget(id: string, arrange: bool): void {
            uiState.editWidget(id, arrange);
        }
        function widget(id: string): void {
            uiState.editDesktopWidget(id, root.focusedScreen());
        }
        function widgetControls(id: string): void {
            uiState.toggleDesktopWidgetControls(id);
        }
        function settings(): void {
            uiState.toggleSettings();
        }
        function drawer(id: string): void {
            if (["settings", "media", "power"].indexOf(id) < 0)
                return;
            uiState.toggleDrawer(id, root.focusedScreen());
        }
        function drawerClose(): void {
            uiState.closeDrawer();
        }
        function drawerStatus(): string {
            function info(drawer) {
                return {
                    open: drawer.open,
                    screen: drawer.screenName,
                    near: drawer.sensorNear,
                    cardHovered: drawer.cardHovered,
                    slide: Math.round(drawer.slide * 100) / 100,
                    width: drawer.contentWidth,
                    height: drawer.contentHeight
                };
            }
            return JSON.stringify({
                drawer: uiState.drawer,
                screen: uiState.drawerScreen,
                drawerEnabled: SettingsStore.data.edge_drawers !== false,
                power: info(powerDrawer),
                settings: info(settingsDrawer),
                media: info(mediaDrawer)
            });
        }
        function reloadSettings(): void {
            SettingsStore.reload();
        }
        function launcherSettings(): string {
            SettingsStore.flush();
            uiState.close();
            uiState.stage = false;
            uiState.helpOpen = false;
            return JSON.stringify(SettingsStore.data);
        }
        function previewPatch(value: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                SettingsStore.patch(JSON.parse(value));
        }
        function previewUndo(): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                SettingsStore.undo();
        }
        function previewClock(): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1" && mainBar.targetFor("clock"))
                mainBar.targetFor("clock").cycleClock();
        }
        function previewSecondary(id: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1" && mainBar.targetFor(id))
                mainBar.targetFor(id).secondary();
        }
        function previewModule(id: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                uiState.configureModule(id);
        }
        function previewEditor(section: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1" && uiState.stageEditor)
                uiState.stageEditor.previewBar(section);
        }
        function previewRemove(id: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1" && uiState.stageEditor)
                uiState.stageEditor.removeBarModule(id);
        }
        function previewWallpaper(path: string, apply: bool): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1" && uiState.stageEditor)
                uiState.stageEditor.chooseWallpaper(path, apply);
        }
        function previewLayout(value: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                SettingsStore.autoLayout(value);
        }
        function previewAlign(value: string): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                SettingsStore.alignWidgets(value);
        }
        function previewFit(): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                SettingsStore.fitWidgets();
        }
        function previewAutoStyle(value: bool): void {
            if (Quickshell.env("RICE_STAGE_PREVIEW") === "1")
                SettingsStore.setWidgetAutoStyle(value);
        }
        function design(page: string): void {
            if (SettingsIndex.designIds().indexOf(page) < 0)
                return;
            uiState.stageTab = page;
            if (!uiState.stage)
                uiState.toggleStage();
            else if (uiState.stageEditor)
                uiState.stageEditor.tab = page;
        }
        function configure(page: string): void {
            if (SettingsIndex.systemPageIds().indexOf(page) < 0)
                return;
            uiState.settingsTo(page);
        }

        function close(): void {
            uiState.close();
            uiState.launcherOpen = false;
            uiState.launcherMode = "";
            uiState.stage = false;
            uiState.helpOpen = false;
            uiState.wallpaperPickerOpen = false;
            uiState.desktopWidgetEditing = "";
            uiState.desktopWidgetControls = "";
            uiState.closeDrawer();
        }

        function status(): string {
            const content = mainBar.popupContent;
            return JSON.stringify({
                popup: uiState.active,
                screen: uiState.screen,
                stage: uiState.stage,
                wallpaperPicker: uiState.wallpaperPickerOpen,
                drawer: uiState.drawer,
                drawerScreen: uiState.drawerScreen,
                launcher: {
                    open: uiState.launcherOpen,
                    screen: uiState.launcherScreen,
                    mode: uiState.launcherMode,
                    loaded: launcherLoader.item !== null,
                    backend: SettingsStore.data.launcher_backend || "native"
                },
                barVisible: mainBar.visible,
                battery: mainBar.batteryReady ? mainBar.batteryPct : null,
                modules: SettingsStore.data.bar_layout,
                workspaces: mainBar.workspaceIds,
                shortcuts: uiState.helpOpen,
                settings: (uiState.stage && uiState.stageTab === "system"),
                settingsPage: uiState.settingsPage,
                settingsDirty: uiState.stageEditor ? uiState.stageEditor.dirty : false,
                desktopWidgets: SettingsStore.data.desktop_widgets.length,
                desktopWidgetEditing: uiState.desktopWidgetEditing,
                desktopWidgetControls: uiState.desktopWidgetControls,
                desktopGrid: {
                    enabled: SettingsStore.data.desktop_grid,
                    size: SettingsStore.data.desktop_grid_size
                },
                systemSampler: systemStats.active,
                sessionActivity: {
                    ready: SessionActivity.ready,
                    active: SessionActivity.active,
                    locked: SessionActivity.locked,
                    outputs: SessionActivity.outputs
                },
                dictation: DictationState.state,
                weather: {
                    active: WeatherState.active,
                    stale: WeatherState.stale,
                    cachedAge: WeatherState.cachedAge,
                    icon: WeatherState.icon,
                    temp: WeatherState.temperature,
                    unit: WeatherState.unitLetter,
                    label: WeatherState.temperatureLabel,
                    loading: WeatherState.loading,
                    error: WeatherState.error,
                    location: WeatherState.locationName,
                    condition: WeatherState.condition,
                    days: WeatherState.forecastDays.length
                },
                saving: SettingsStore.busy,
                settingsError: SettingsStore.error,
                hiddenModules: mainBar.hiddenModules,
                contextModule: uiState.contextModule,
                barReady: SettingsStore.ready,
                barFullscreen: mainBar.fullscreen,
                barScreen: mainBar.screenName,
                autohide: {
                    enabled: mainBar.autoHide,
                    revealed: mainBar.revealed,
                    pinned: mainBar.pinned,
                    edge: mainBar.revealSensorVisible
                },
                popupDetails: content ? {
                    compact: content.compact === undefined ? null : content.compact,
                    browsing: content.browsing === undefined ? null : content.browsing,
                    outputsOpen: content.outputsOpen === undefined ? null : content.outputsOpen,
                    microphoneOpen: content.microphoneOpen === undefined ? null : content.microphoneOpen
                } : null,
                clockCenter: mainBar.targetFor("clock") ? mainBar.targetFor("clock").mapToItem(mainBar.contentItem, mainBar.targetFor("clock").width / 2, 0).x : null,
                barGeometry: {
                    width: mainBar.width,
                    height: mainBar.height,
                    top: mainBar.margins.top,
                    left: mainBar.margins.left,
                    right: mainBar.margins.right,
                    reserved: mainBar.exclusiveZone,
                    screenWidth: Quickshell.screens.length > 0 ? Quickshell.screens[0].width : 0,
                    style: mainBar.settings.data.bar_style
                },
                theme: {
                    accent: Theme.accent.toString(),
                    background: Theme.bg.toString(),
                    font: Theme.font,
                    calendar: Theme.calendarStyle
                },
                editor: uiState.stage && stageLoader.item ? {
                    tab: stageLoader.item.tab,
                    dirty: stageLoader.item.dirty,
                    selectedModule: stageLoader.item.currentBarModule,
                    moduleSection: stageLoader.item.barSection,
                    effectiveOptions: stageLoader.item.barOptions,
                    selectedWallpaper: stageLoader.item.currentWallpaper,
                    libraryError: stageLoader.item.libraryError,
                    canUndo: SettingsStore.canUndo,
                    confirmClose: stageLoader.item.closePending,
                    arranging: stageLoader.item.arranging,
                    draft: stageLoader.item.draft,
                    message: stageLoader.item.status,
                    wallpapers: stageLoader.item.walls.length,
                    thumbnailItems: stageLoader.item.thumbnailItems,
                    matches: stageLoader.item.filteredWalls.length
                } : null
            });
        }
    }
}
