pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    function clientFor(t, index) {
        const object = t.lastIpcObject || {};
        const workspace = t.workspace || object.workspace || {};
        const monitor = t.monitor || null;
        return {
            address: t.address,
            title: t.title,
            class: object.class || "",
            workspace: {
                id: workspace.id !== undefined ? workspace.id : 0,
                name: workspace.name || "",
                type: workspace.type || ""
            },
            monitor: monitor ? monitor.id : (object.monitor !== undefined ? object.monitor : -1),
            fullscreen: object.fullscreen !== undefined ? object.fullscreen : (workspace.hasFullscreen ? 2 : 0),
            focusHistoryID: object.focusHistoryID,
            order: index,
            active: t.activated === true
        };
    }
    function monitorFor(m) {
        const object = m.lastIpcObject || {};
        const workspace = m.activeWorkspace;
        const special = object.specialWorkspace || {};
        return {
            id: m.id,
            name: m.name,
            description: m.description,
            x: m.x,
            y: m.y,
            width: m.width,
            height: m.height,
            scale: m.scale,
            focused: m.focused === true,
            activeWorkspace: workspace ? {
                id: workspace.id,
                name: workspace.name,
                hasFullscreen: workspace.hasFullscreen === true
            } : null,
            specialWorkspace: {
                id: special.id || 0,
                name: special.name || ""
            }
        };
    }

    readonly property var clients: Hyprland.toplevels ? Hyprland.toplevels.values.map((t, i) => clientFor(t, i)) : []
    readonly property var monitors: Hyprland.monitors ? Hyprland.monitors.values.map(monitorFor) : []

    property bool needClients: false
    property bool needMonitors: false
    function requestClients() {
        needClients = true;
        settle.restart();
    }
    function requestMonitors() {
        needMonitors = true;
        settle.restart();
    }
    function refresh() {
        needClients = true;
        needMonitors = true;
        settle.restart();
    }
    Timer {
        id: settle
        interval: 150
        onTriggered: {
            if (root.needClients)
                Hyprland.refreshToplevels();
            if (root.needMonitors)
                Hyprland.refreshMonitors();
            root.needClients = false;
            root.needMonitors = false;
        }
    }
    Connections {
        target: Hyprland
        ignoreUnknownSignals: true
        function onRawEvent(event) {
            const name = event.name;
            if (["monitoradded", "monitorremoved", "monitoraddedv2", "monitorremovedv2"].indexOf(name) >= 0) {
                root.requestClients();
                root.requestMonitors();
                return;
            }
            if (["workspace", "workspacev2", "activespecial", "moveworkspacev2"].indexOf(name) >= 0) {
                root.requestMonitors();
                return;
            }
            if (["openwindow", "closewindow", "fullscreen", "activewindowv2", "movewindowv2", "changefloatingmode"].indexOf(name) >= 0)
                root.requestClients();
        }
    }
}
