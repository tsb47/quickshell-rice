import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import ".."

Card {
    id: root
    property var ui
    property var settings: null
    property bool workspaceMode: false
    property string searchText: ""
    property string selectedAddress: ""

    pad: 16
    implicitWidth: 440
    implicitHeight: body.implicitHeight + pad * 2

    readonly property var options: settings ? ModuleSettings.options("title", settings.data.bar_widget_settings) : ({})
    readonly property int currentWorkspace: {
        const monitors = DesktopState.monitors || [];
        const monitor = monitors.find(m => m.focused);
        return monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 0;
    }
    readonly property bool includeSpecial: options.includeSpecial === true
    readonly property string scope: workspaceMode ? "all" : (options.scope || "all")
    readonly property string sortMode: options.sortMode || "workspace"
    readonly property bool grouped: options.groupWorkspaces !== false
    readonly property var windows: buildWindows()
    readonly property var rows: buildRows()
    readonly property var windowOrder: rows.filter(row => row.kind === "window").map(row => row.client.address)
    readonly property string activeAddress: {
        const clients = DesktopState.clients || [];
        const active = clients.find(client => client.active === true) || clients.find(client => Number(client.focusHistoryID) === 0);
        return active ? active.address : "";
    }

    onRowsChanged: ensureSelection(false)
    Component.onCompleted: DesktopState.refresh()
    // A Timer is destroyed with this popup; Qt.callLater closures survived
    // destruction and threw "invalid context" errors when switching popups.
    Timer {
        interval: 0
        running: true
        onTriggered: {
            root.ensureSelection(true);
            search.forceActiveFocus();
        }
    }

    function isSpecial(client) {
        const workspace = client.workspace || {};
        return !workspace.id || workspace.id <= 0 || workspace.type === "special";
    }
    function workspaceKey(client) {
        if (isSpecial(client))
            return "special:" + ((client.workspace && client.workspace.name) || "");
        return String((client.workspace && client.workspace.id) || 0);
    }
    function workspaceLabel(client) {
        const workspace = client.workspace || {};
        const key = String(workspace.id || workspace.name || "");
        const names = settings && settings.data.workspace_names ? settings.data.workspace_names : {};
        if (names[key])
            return names[key];
        if (isSpecial(client))
            return workspace.name ? String(workspace.name).replace("special:", "") : "Special";
        return workspace.name || String(workspace.id || "?");
    }
    function focusRank(client) {
        const value = Number(client.focusHistoryID);
        return Number.isFinite(value) ? value : (Number.isFinite(Number(client.order)) ? Number(client.order) : 9999);
    }
    function searchTextFor(client) {
        return (String(client.title || "") + " " + String(client.class || "") + " " + workspaceLabel(client)).toLowerCase();
    }
    function buildWindows() {
        const clients = DesktopState.clients || [];
        const query = searchText.toLowerCase();
        let list = clients.filter(client => {
            if (!client)
                return false;
            if (!includeSpecial && isSpecial(client))
                return false;
            if (scope === "current" && !isSpecial(client) && client.workspace.id !== currentWorkspace)
                return false;
            if (query.length && searchTextFor(client).indexOf(query) < 0)
                return false;
            return true;
        });
        list.sort((a, b) => {
            if (sortMode === "recent")
                return focusRank(a) - focusRank(b) || String(a.title || "").localeCompare(String(b.title || ""));
            if (sortMode === "app")
                return String(a.class || "").localeCompare(String(b.class || "")) || focusRank(a) - focusRank(b);
            if (sortMode === "title")
                return String(a.title || a.class || "").localeCompare(String(b.title || b.class || "")) || focusRank(a) - focusRank(b);
            const aw = isSpecial(a) ? 0 : ((a.workspace && a.workspace.id) || 0);
            const bw = isSpecial(b) ? 0 : ((b.workspace && b.workspace.id) || 0);
            return aw - bw || focusRank(a) - focusRank(b) || String(a.title || "").localeCompare(String(b.title || ""));
        });
        return list;
    }
    function buildRows() {
        const list = windows;
        const out = [];
        let index = 0;
        if (!grouped) {
            for (const client of list) {
                out.push({
                    kind: "window",
                    client: client,
                    windowIndex: index++,
                    key: "w:" + client.address
                });
            }
            return out;
        }
        let lastKey = null;
        for (const client of list) {
            const key = workspaceKey(client);
            if (key !== lastKey) {
                lastKey = key;
                const count = list.filter(item => workspaceKey(item) === key).length;
                const prefix = isSpecial(client) ? "Special" : "Workspace";
                out.push({
                    kind: "header",
                    key: "h:" + key,
                    label: prefix + " " + workspaceLabel(client) + " · " + count
                });
            }
            out.push({
                kind: "window",
                client: client,
                windowIndex: index++,
                key: "w:" + client.address
            });
        }
        return out;
    }
    function ensureSelection(preferActive) {
        const order = windowOrder;
        if (!order.length) {
            selectedAddress = "";
            return;
        }
        if (order.indexOf(selectedAddress) >= 0)
            return;
        if (preferActive && order.indexOf(activeAddress) >= 0) {
            selectedAddress = activeAddress;
            return;
        }
        selectedAddress = order[0];
    }
    function revealSelection() {
        const index = rows.findIndex(row => row.kind === "window" && row.client.address === selectedAddress);
        if (index >= 0)
            list.positionViewAtIndex(index, ListView.Contain);
    }
    function moveSelection(delta) {
        const order = windowOrder;
        if (!order.length)
            return;
        let index = order.indexOf(selectedAddress);
        if (index < 0)
            index = delta > 0 ? -1 : 0;
        index = Math.max(0, Math.min(order.length - 1, index + delta));
        selectedAddress = order[index];
        revealSelection();
    }
    function activateSelection() {
        const row = rows.find(item => item.kind === "window" && item.client.address === selectedAddress);
        if (row)
            focusClient(row.client);
        else if (windows.length)
            focusClient(windows[0]);
    }
    function focusClient(client) {
        if (!client)
            return;
        Hyprland.dispatch('hl.dsp.focus({window=' + JSON.stringify("address:" + client.address) + '})');
        ui.close();
    }
    function closeClient(client) {
        if (!client)
            return;
        Hyprland.dispatch('hl.dsp.window.close({window=' + JSON.stringify("address:" + client.address) + '})');
        DesktopState.refresh();
    }
    function rowSubtext(client) {
        const parts = [];
        if (options.showApp !== false)
            parts.push(String(client.class || ""));
        if (options.showWorkspace !== false)
            parts.push("Workspace " + workspaceLabel(client));
        return parts.filter(part => part.length > 0).join(" · ");
    }

    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 8

        DialogHeader {
            width: parent.width
            symbol: root.workspaceMode ? "workspaces" : "title"
            title: root.workspaceMode ? "Workspaces & windows" : "Switch window"
            meta: root.windows.length + " windows"
            detail: root.workspaceMode ? "Arrange" : ""
        }

        Field {
            id: search
            width: parent.width
            placeholderText: "Search apps, titles or workspaces…"
            Accessible.name: "Search windows"
            onTextChanged: {
                root.searchText = text;
                root.ensureSelection(false);
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Down) {
                    root.moveSelection(1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up) {
                    root.moveSelection(-1);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    root.activateSelection();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    root.ui.close();
                    event.accepted = true;
                }
            }
        }

        Flow {
            visible: root.workspaceMode
            width: parent.width
            spacing: 5
            Repeater {
                model: Array.from({
                    length: Math.max(4, ...root.windows.filter(w => w.workspace && w.workspace.id).map(w => w.workspace.id))
                }, (_, i) => i + 1).slice(0, 30)
                ActionButton {
                    required property int modelData
                    text: String(modelData) + (root.settings && root.settings.data.workspace_names[String(modelData)] ? " · " + root.settings.data.workspace_names[String(modelData)] : "") + " (" + root.windows.filter(w => w.workspace && w.workspace.id === modelData).length + ")"
                    onClicked: {
                        Hyprland.dispatch('hl.dsp.focus({workspace="' + modelData + '"})');
                        root.ui.close();
                    }
                }
            }
        }

        Row {
            visible: root.workspaceMode && !!root.settings
            spacing: 5
            Field {
                id: workspaceNumber
                width: 52
                text: "1"
                Accessible.name: "Workspace number"
                validator: IntValidator {
                    bottom: 1
                    top: 99
                }
            }
            Field {
                id: workspaceName
                width: 170
                placeholderText: "Workspace label"
                Accessible.name: "Workspace label"
            }
            ActionButton {
                text: "Name"
                enabled: workspaceNumber.acceptableInput
                onClicked: {
                    const names = Object.assign({}, root.settings.data.workspace_names, {
                        [workspaceNumber.text]: workspaceName.text
                    });
                    root.settings.change("workspace_names", names);
                }
            }
        }

        ListView {
            id: list
            width: parent.width
            height: contentHeight
            clip: true
            spacing: 3
            model: root.rows
            Controls.ScrollBar.vertical: Controls.ScrollBar {}

            delegate: Item {
                required property var modelData
                width: ListView.view.width
                height: modelData.kind === "header" ? headerLabel.implicitHeight + 8 : windowRow.height

                SectionLabel {
                    id: headerLabel
                    visible: modelData.kind === "header"
                    width: parent.width
                    text: modelData.kind === "header" ? modelData.label : ""
                }

                Row {
                    id: windowRow
                    visible: modelData.kind === "window"
                    width: parent.width
                    height: menuRow.implicitHeight
                    spacing: 4

                    MenuRow {
                        id: menuRow
                        width: parent.width - (root.options.showClose !== false ? 42 : 0)
                        text: modelData.kind === "window" ? (modelData.client.title || modelData.client.class || "") : ""
                        subtext: modelData.kind === "window" ? root.rowSubtext(modelData.client) : ""
                        active: modelData.kind === "window" && root.selectedAddress === modelData.client.address
                        trailing: modelData.kind === "window" && root.options.showActive !== false && modelData.client.address === root.activeAddress ? "●" : ""
                        onClicked: if (modelData.kind === "window")
                            root.focusClient(modelData.client)
                    }

                    Item {
                        visible: root.options.showClose !== false
                        width: visible ? 36 : 0
                        height: windowRow.height
                        ActionButton {
                            anchors.centerIn: parent
                            symbol: "close"
                            tooltip: "Close window"
                            implicitHeight: 34
                            onClicked: if (modelData.kind === "window")
                                root.closeClient(modelData.client)
                        }
                    }
                }
            }
        }

        SectionLabel {
            visible: root.windows.length === 0
            text: root.searchText.length ? "No windows match your search" : (root.includeSpecial ? "No windows found" : "No windows on ordinary workspaces")
        }
    }
}
