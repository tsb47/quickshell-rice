import QtQuick
import Quickshell.Hyprland

QtObject {
    id: root

    property string active: ""
    property string screen: ""
    property bool launcherOpen: false
    property string launcherScreen: ""
    property string launcherMode: ""
    property bool stage: false
    property bool stagePrewarm: false
    onStagePrewarmChanged: if (stagePrewarm)
        prewarmTimer.restart()
    property Timer prewarmTimer: Timer {
        interval: 12000
        onTriggered: root.stagePrewarm = false
    }
    property bool wallpaperPickerOpen: false
    property bool pointerOpened: false
    property bool pinned: false
    property string drawer: ""
    property string drawerScreen: ""
    property var stageEditor: null
    property string stageTab: "wallpaper"
    property string wallpaperQuery: ""
    property real wallpaperScroll: 0
    property bool wallpaperVisited: false
    property string wallpaperCollection: "all"
    property bool helpOpen: false
    property string settingsPage: "appearance"
    property string contextModule: ""
    property string selectedBarModule: "workspaces"
    property string selectedDesktopWidget: ""
    property bool desktopArrangeRequested: false
    property string desktopWidgetEditing: ""
    property string desktopWidgetEditScreen: ""
    property string desktopWidgetControls: ""
    function toggleDesktopWidgetControls(id) {
        root.desktopWidgetControls = root.desktopWidgetControls === id ? "" : id;
    }
    function editDesktopWidget(id, screenName) {
        root.wallpaperPickerOpen = false;
        if (root.stage && root.stageEditor && !root.stageEditor.requestClose())
            return;
        root.active = "";
        root.helpOpen = false;
        root.pinned = false;
        root.desktopWidgetEditing = id;
        if (screenName)
            root.desktopWidgetEditScreen = screenName;
    }
    function closeDesktopWidget() {
        root.desktopWidgetEditing = "";
    }
    function context(id, screenName) {
        if (active === "context" && contextModule !== id)
            active = "";
        contextModule = id;
        open("context", screenName, true);
    }
    function configureModule(id) {
        selectedBarModule = id;
        stageTab = "bar";
        active = "";
        pinned = false;
        helpOpen = false;
        closeDrawer();
        stage = true;
        if (stageEditor)
            stageEditor.selectBarModule(id);
    }
    function openDrawer(id, screenName) {
        if (!id)
            return;
        if (!screenName)
            screenName = root.screen;
        if (root.stage)
            return;
        if (root.drawer === id && root.drawerScreen === screenName)
            return;
        root.launcherOpen = false;
        root.launcherMode = "";
        root.active = "";
        root.pinned = false;
        root.pointerOpened = false;
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        root.helpOpen = false;
        root.drawer = id;
        root.drawerScreen = screenName;
    }
    function toggleDrawer(id, screenName) {
        if (root.drawer === id && root.drawerScreen === (screenName || root.screen))
            root.closeDrawer();
        else
            root.openDrawer(id, screenName);
    }
    function closeDrawer() {
        root.drawer = "";
        root.drawerScreen = "";
    }
    function openDesign(tab) {
        root.closeDrawer();
        root.launcherOpen = false;
        root.launcherMode = "";
        root.active = "";
        root.pinned = false;
        root.pointerOpened = false;
        root.helpOpen = false;
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        if (!root.stage && Hyprland.focusedMonitor)
            root.screen = Hyprland.focusedMonitor.name;
        root.stage = true;
        root.stageTab = tab;
        if (root.stageEditor)
            root.stageEditor.tab = tab;
    }
    function openSystem(page) {
        root.closeDrawer();
        root.settingsTo(page);
    }
    function toggleWallpapers() {
        launcherOpen = false;
        launcherMode = "";
        if (root.stage && root.stageEditor && !root.stageEditor.requestClose())
            return;
        root.closeDrawer();
        root.active = "";
        root.pinned = false;
        root.helpOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        root.wallpaperPickerOpen = !root.wallpaperPickerOpen;
    }
    function closeWallpapers() {
        root.wallpaperPickerOpen = false;
    }

    function settingsTo(page) {
        launcherOpen = false;
        launcherMode = "";
        root.closeDrawer();
        if (!stage && Hyprland.focusedMonitor)
            screen = Hyprland.focusedMonitor.name;
        wallpaperPickerOpen = false;
        active = "";
        pinned = false;
        helpOpen = false;
        desktopWidgetEditing = "";
        desktopWidgetControls = "";
        settingsPage = page;
        stage = true;
        stageTab = "system";
        if (stageEditor) {
            stageEditor.tab = "system";
            stageEditor.systemPage = page;
        }
    }

    function toggleLauncher(mode) {
        if (root.launcherOpen) {
            if (mode && mode !== root.launcherMode) {
                root.launcherMode = mode;
                if (Hyprland.focusedMonitor)
                    root.launcherScreen = Hyprland.focusedMonitor.name;
                return;
            }
            root.closeLauncher();
            return;
        }
        if (root.stage && root.stageEditor && !root.stageEditor.requestClose())
            return;
        root.active = "";
        root.pinned = false;
        root.helpOpen = false;
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        root.stage = false;
        root.closeDrawer();
        if (Hyprland.focusedMonitor)
            root.launcherScreen = Hyprland.focusedMonitor.name;
        root.launcherMode = mode || "";
        root.launcherOpen = true;
        root.pointerOpened = false;
    }

    function closeLauncher() {
        root.launcherOpen = false;
        root.launcherMode = "";
    }

    function openLauncher(mode) {
        if (root.launcherOpen) {
            if (mode)
                root.launcherMode = mode;
            return;
        }
        root.toggleLauncher(mode);
    }

    function preview(id, screenName) {
        root.launcherOpen = false;
        root.launcherMode = "";
        root.closeDrawer();
        if (root.stage || root.helpOpen || root.wallpaperPickerOpen)
            return;
        if (root.desktopWidgetEditing.length > 0)
            return;
        if (!root.active.length)
            root.pinned = false;
        if (root.pinned && root.active.length)
            return;
        if (root.active === id && root.screen === screenName)
            return;
        root.helpOpen = false;
        root.screen = screenName;
        root.active = id;
        root.pointerOpened = false;
        root.pinned = false;
    }

    function open(id, screenName, byPointer) {
        root.launcherOpen = false;
        root.launcherMode = "";
        root.closeDrawer();
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        if (root.stage && root.stageEditor && !root.stageEditor.requestClose())
            return;
        root.helpOpen = false;
        if (root.active === id && root.screen === screenName) {
            if (byPointer === true) {
                if (root.pinned) {
                    root.pinned = false;
                    root.active = "";
                } else
                    root.pinned = true;
            } else {
                root.active = "";
                root.pinned = false;
            }
            root.pointerOpened = false;
            return;
        }
        root.stage = false;
        root.pointerOpened = byPointer === true;
        root.pinned = byPointer === true;
        root.screen = screenName;
        root.active = id;
    }

    function close() {
        root.active = "";
        root.pinned = false;
        root.launcherOpen = false;
        root.launcherMode = "";
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        root.wallpaperPickerOpen = false;
        root.pointerOpened = false;
        root.closeDrawer();
    }

    function prewarmStage() {
        root.stagePrewarm = true;
    }
    function toggleStage() {
        root.launcherOpen = false;
        root.launcherMode = "";
        root.closeDrawer();
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        if (!root.stage && Hyprland.focusedMonitor)
            root.screen = Hyprland.focusedMonitor.name;
        root.helpOpen = false;
        root.active = "";
        root.pinned = false;
        root.pointerOpened = false;
        if (root.stage && root.stageEditor)
            root.stageEditor.requestClose();
        else {
            root.stage = true;
            if (root.stageEditor)
                root.stageEditor.tab = root.stageTab === "system" ? "wallpaper" : root.stageTab;
        }
    }

    function editWidget(id, arrange) {
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        root.closeDrawer();
        if (root.stage && root.stageEditor && !root.stageEditor.requestClose())
            return;
        root.active = "";
        root.pinned = false;
        root.helpOpen = false;
        root.selectedDesktopWidget = id;
        root.desktopArrangeRequested = arrange === true;
        root.stageTab = "widgets";
        if (root.stage && root.stageEditor) {
            root.stageEditor.tab = "widgets";
            root.stageEditor.selectedWidget = id;
            if (arrange === true)
                root.stageEditor.arranging = true;
        } else
            root.stage = true;
    }

    function toggleHelp() {
        root.launcherOpen = false;
        root.launcherMode = "";
        root.closeDrawer();
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        if (root.stage && root.stageEditor && !root.stageEditor.requestClose())
            return;
        root.active = "";
        root.pinned = false;
        root.helpOpen = !root.helpOpen;
    }
    function toggleSettings() {
        root.launcherOpen = false;
        root.launcherMode = "";
        root.closeDrawer();
        root.wallpaperPickerOpen = false;
        root.desktopWidgetEditing = "";
        root.desktopWidgetControls = "";
        if (!root.stage && Hyprland.focusedMonitor)
            root.screen = Hyprland.focusedMonitor.name;
        root.active = "";
        root.pinned = false;
        root.helpOpen = false;
        if (root.stage && root.stageEditor && root.stageEditor.tab === "system") {
            root.stageEditor.requestClose();
            return;
        }
        root.stage = true;
        root.stageTab = "system";
        if (root.settingsPage === "appearance")
            root.settingsPage = "display";
        if (root.stageEditor) {
            root.stageEditor.tab = "system";
            root.stageEditor.systemPage = root.settingsPage;
        }
    }
}
