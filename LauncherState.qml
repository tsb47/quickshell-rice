import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "."
import "launcher/prefix.js" as Prefix
import "launcher/score.js" as Score
import "launcher/calc.js" as Calc
import "launcher/web.js" as Web
import "SettingsIndex.js" as SettingsIndex

QtObject {
    id: root

    property var settings: null
    property var ui: null
    property bool opened: false
    property string query: ""
    property string scope: "all"
    property int selected: 0
    property bool helpOpen: false
    property bool actionsOpen: false
    property int actionIndex: 0
    property string pendingCommand: ""
    property var usage: ({})
    property var appEntries: []
    property var recentFiles: []
    property var fileRows: []
    property var clipboardRows: []
    property var results: []
    property bool filesLoading: false
    property bool clipboardLoading: false
    property bool clipboardLoaded: false
    property bool calcLoading: false
    property string calcExternal: ""
    property string calcExternalExpr: ""
    property int fileGeneration: 0
    property var pendingRow: null
    property bool pendingAlternate: false
    property bool dirty: true
    property var appIndex: []
    property var appPins: ({})
    property var appHides: ({})
    property var iconCache: ({})
    property var actionCache: ({})
    property var dirRows: []
    property string fileError: ""
    property string pendingFileText: ""
    property string runningCalc: ""
    property string pendingCalc: ""
    property bool usageLoaded: false

    readonly property string home: Paths.home
    readonly property string shellPath: home + "/.config/quickshell/rice"
    readonly property string terminal: Paths.helper("rice-terminal")
    readonly property string statePath: (Paths.state) + "/rice/launcher-usage.json"
    readonly property var route: Prefix.route(root.query)
    readonly property string mode: root.route.prefix.length > 0 ? root.route.id : root.scope
    readonly property string searchText: root.route.prefix.length > 0 ? root.route.query : root.query
    readonly property var modeMeta: Prefix.meta(root.mode)
    readonly property var currentRow: root.results.length > 0 && root.selected >= 0 && root.selected < root.results.length ? root.results[root.selected] : null
    readonly property var currentActions: root.currentRow && root.currentRow.actions ? root.currentRow.actions : []
    readonly property bool commandConfirm: root.data("launcher_command_confirm", false) === true
    readonly property bool iconsEnabled: root.data("launcher_icons", true) !== false && root.data("launcher_style", "desktop") !== "minimal"
    property var providers: LauncherProviders {
        owner: root
    }

    function data(key, fallback) {
        if (!root.settings || !root.settings.data)
            return fallback;
        var value = root.settings.data[key];
        return value === undefined || value === null ? fallback : value;
    }

    function providerEnabled(id) {
        var providers = root.data("launcher_providers", null);
        if (!providers || typeof providers !== "object")
            return true;
        return providers[id] !== false;
    }

    function maxResults() {
        var value = Number(root.data("launcher_max_results", 10));
        return isFinite(value) ? Math.max(4, Math.min(30, Math.round(value))) : 10;
    }

    function maxFiles() {
        var value = Number(root.data("launcher_max_files", 24));
        return isFinite(value) ? Math.max(8, Math.min(60, Math.round(value))) : 24;
    }

    function webEngine() {
        return String(root.data("launcher_web_engine", "ddg") || "ddg");
    }

    function pinnedApps() {
        var list = root.data("launcher_pinned_apps", []);
        return Array.isArray(list) ? list : [];
    }

    function hiddenApps() {
        var list = root.data("launcher_hidden_apps", []);
        return Array.isArray(list) ? list : [];
    }

    function bump(key) {
        if (!key)
            return;
        var next = Object.assign({}, root.usage && typeof root.usage === "object" ? root.usage : {});
        next[key] = (Number(next[key]) || 0) + 1;
        var limit = Number(root.data("launcher_history_limit", 50));
        if (!isFinite(limit))
            limit = 50;
        limit = Math.max(10, Math.min(500, Math.round(limit)));
        var entries = Object.keys(next).map(function (name) {
            return [name, Number(next[name]) || 0];
        });
        entries.sort(function (a, b) {
            return b[1] - a[1];
        });
        var trimmed = ({});
        for (var i = 0; i < entries.length && i < limit; i++)
            trimmed[entries[i][0]] = entries[i][1];
        root.usage = trimmed;
        try {
            usageFile.setText(JSON.stringify(trimmed));
        } catch (error) {}
    }

    function clearUsage() {
        root.usage = ({});
        try {
            usageFile.setText("{}");
        } catch (error) {}
        root.refresh();
    }

    function open(initialMode) {
        root.query = "";
        var requested = initialMode && String(initialMode).length > 0 ? String(initialMode) : String(root.data("launcher_scope", "all"));
        // Allow every registered prefix mode, not just all/apps.
        root.scope = Prefix.ids().indexOf(requested) >= 0 ? requested : "all";
        root.selected = 0;
        root.helpOpen = false;
        root.actionsOpen = false;
        root.actionIndex = 0;
        root.pendingCommand = "";
        root.pendingRow = null;
        root.pendingAlternate = false;
        root.fileRows = [];
        root.clipboardRows = [];
        root.clipboardLoaded = false;
        root.calcExternal = "";
        root.calcExternalExpr = "";
        root.calcLoading = false;
        root.filesLoading = false;
        root.dirRows = [];
        root.pendingFileText = "";
        root.pendingCalc = "";
        root.runningCalc = "";
        // A pending row from a previous close must never fire into a reopened
        // launcher 120 ms later.
        root.pendingRow = null;
        root.pendingAlternate = false;
        root.closeTimer.stop();
        root.opened = true;
        root.refreshApps();
        root.refreshSets();
        root.refresh(true);
        root.scheduleAsync();
    }

    function close() {
        root.opened = false;
        root.helpOpen = false;
        root.actionsOpen = false;
        root.pendingCommand = "";
    }

    function setQuery(value) {
        var next = String(value === undefined || value === null ? "" : value);
        if (root.query === next)
            return;
        root.query = next;
        root.selected = 0;
        root.actionsOpen = false;
        root.actionIndex = 0;
        root.pendingCommand = "";
        root.dirty = true;
        // Coalesce ranking: typing at 10 Hz should not rebuild every provider
        // and every row object per keystroke.
        root.queryDebounce.restart();
        root.scheduleAsync();
    }

    function setScope(value) {
        var next = String(value || "all");
        if (next === "all" || Prefix.ids().indexOf(next) < 0)
            next = "all";
        if (root.route.prefix.length > 0)
            root.query = root.route.query;
        root.scope = next;
        root.selected = 0;
        root.actionsOpen = false;
        root.actionIndex = 0;
        root.refresh();
        root.scheduleAsync();
    }

    function cycleScope(delta) {
        var ids = Prefix.ids();
        var current = root.mode;
        var index = ids.indexOf(current);
        if (index < 0)
            index = 0;
        index = (index + (delta || 1) + ids.length) % ids.length;
        root.setScope(ids[index]);
    }

    function refreshApps() {
        root.appEntries = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        root.appIndex = Score.index(root.appEntries);
    }

    function refreshSets() {
        var pins = ({}), hides = ({});
        root.pinnedApps().forEach(function (id) {
            pins[id] = true;
        });
        root.hiddenApps().forEach(function (id) {
            hides[id] = true;
        });
        root.appPins = pins;
        root.appHides = hides;
        root.actionCache = ({});
    }

    function iconPath(name) {
        if (!name)
            return "";
        if (root.iconCache[name] === undefined)
            root.iconCache[name] = Quickshell.iconPath(name, true);
        return root.iconCache[name];
    }

    function refresh(force) {
        if (!root.settings)
            return;
        // The shell prewarms this object; searching while the surface is closed
        // was pure background work. Mark dirty and refresh on open instead.
        if (!root.opened && force !== true) {
            root.dirty = true;
            return;
        }
        root.dirty = false;
        var out = [];
        var text = root.searchText.trim();
        var limit = root.maxResults();
        var mode = root.mode;

        if (mode === "all") {
            out = out.concat(root.providers.appResults(text, text.length === 0 ? Math.min(8, limit) : Math.min(6, limit)));
            if (text.length > 0 && root.providerEnabled("windows"))
                out = out.concat(root.providers.windowResults(text, 3));
            if (root.providerEnabled("files") && root.data("launcher_show_recent_files", true) === true && text.length > 1)
                out = out.concat(root.providers.recentResults(text, 3));
            if (text.length > 0 && root.providerEnabled("settings"))
                out = out.concat(root.providers.settingsResults(text, 3));
            if (text.length > 0 && root.providerEnabled("actions"))
                out = out.concat(root.providers.actionResults(text, 3));
            if (text.length === 0) {
                if (root.providerEnabled("files") && root.data("launcher_show_recent_files", true) === true)
                    out = out.concat(root.providers.recentResults("", 4));
                if (root.providerEnabled("actions"))
                    out = out.concat(root.providers.actionResults("", 5));
            }
            if (text.length > 0 && root.providerEnabled("calc")) {
                var calc = root.providers.inlineCalc(text);
                if (calc)
                    out.push(calc);
            }
            if (text.length > 0 && root.providerEnabled("web")) {
                var web = root.providers.webResult(text);
                if (web)
                    out.push(web);
            }
        } else if (mode === "apps") {
            out = root.providers.appResults(text, limit);
        } else if (mode === "files") {
            out = root.providers.fileResults(text, limit);
        } else if (mode === "settings") {
            out = root.providers.settingsResults(text, limit);
        } else if (mode === "actions") {
            out = root.providers.actionResults(text, limit);
        } else if (mode === "windows") {
            out = root.providers.windowResults(text, limit);
        } else if (mode === "web") {
            if (text.length > 0) {
                var onlyWeb = root.providers.webResult(text);
                if (onlyWeb)
                    out.push(onlyWeb);
            }
        } else if (mode === "calc") {
            out = root.providers.calcResults(text);
        } else if (mode === "clipboard") {
            out = root.providers.clipboardResults(text, limit);
        } else if (mode === "commands") {
            out = root.providers.commandResults(text, limit);
        }

        root.results = out;
        if (root.selected >= out.length)
            root.selected = Math.max(0, out.length - 1);
        if (root.selected < 0)
            root.selected = 0;
        if (root.actionsOpen && root.currentActions.length === 0)
            root.actionsOpen = false;
        if (root.actionIndex >= root.currentActions.length)
            root.actionIndex = Math.max(0, root.currentActions.length - 1);
    }

    function scheduleAsync() {
        if (!root.opened)
            return;
        if (root.mode === "files") {
            if (root.searchText.trim().length === 0) {
                root.fileRows = [];
                root.filesLoading = false;
                root.fileDebounce.stop();
            } else {
                root.fileDebounce.restart();
            }
        } else {
            root.fileRows = [];
            root.filesLoading = false;
            root.fileDebounce.stop();
        }
        if (root.mode === "clipboard") {
            if (!root.clipboardLoaded)
                root.clipboardDebounce.restart();
        } else {
            root.clipboardDebounce.stop();
        }
        if (root.mode === "calc") {
            root.calcDebounce.restart();
        } else {
            root.calcDebounce.stop();
            root.calcExternal = "";
            root.calcExternalExpr = "";
            root.calcLoading = false;
        }
        if (root.mode === "windows")
            DesktopState.requestClients();
    }

    function move(delta) {
        if (root.actionsOpen) {
            root.actionIndex = Math.max(0, Math.min(root.currentActions.length - 1, root.actionIndex + delta));
            return;
        }
        if (root.results.length === 0)
            return;
        root.selected = Math.max(0, Math.min(root.results.length - 1, root.selected + delta));
    }

    function first() {
        if (root.actionsOpen)
            root.actionIndex = 0;
        else
            root.selected = 0;
    }
    function last() {
        if (root.actionsOpen)
            root.actionIndex = Math.max(0, root.currentActions.length - 1);
        else
            root.selected = Math.max(0, root.results.length - 1);
    }

    function toggleHelp() {
        root.helpOpen = !root.helpOpen;
        root.actionsOpen = false;
    }

    function openActions() {
        if (root.currentActions.length === 0)
            return;
        root.actionsOpen = true;
        root.actionIndex = 0;
    }

    function closeActions() {
        root.actionsOpen = false;
        root.actionIndex = 0;
    }

    function runAction(index) {
        var row = root.currentRow;
        if (!row)
            return;
        var action = row.actions && row.actions[index];
        if (!action)
            return;
        root.actionsOpen = false;
        var id = action.id;
        if (id === "launch") {
            root.launchRow(row, false);
            return;
        }
        if (id === "terminal") {
            root.launchRow(row, true);
            return;
        }
        if (id === "pin") {
            root.togglePin(row.entry);
            return;
        }
        if (id === "unpin") {
            root.togglePin(row.entry);
            return;
        }
        if (id === "hide") {
            root.hideApp(row.entry);
            return;
        }
        if (id === "focus") {
            root.focusWindow(row.client);
            return;
        }
        if (id === "close") {
            root.closeWindow(row.client);
            return;
        }
        if (id === "open") {
            root.openFile(row.path);
            return;
        }
        if (id === "reveal") {
            root.revealFile(row.path);
            return;
        }
        if (id === "copyPath") {
            root.copy(row.path);
            return;
        }
        if (id === "copy") {
            root.copy(row.copyText || row.body || row.value || row.title);
            return;
        }
        if (id === "copyExpression") {
            root.copy(row.expression || "");
            return;
        }
        if (id === "delete") {
            root.deleteClip(row.clipId);
            return;
        }
        if (id === "run") {
            root.launchRow(row, false);
            return;
        }
        if (id.indexOf("desktop:") === 0 && action.desktopAction) {
            root.launchDesktopAction(row.entry, action.desktopAction);
            return;
        }
        if (action.command) {
            root.runCommand(action.command);
            return;
        }
    }

    function launch(index, alternate) {
        var row = root.results[index];
        if (!row)
            return;
        if (row.kind === "hint")
            return;
        if (row.kind === "command" && root.commandConfirm && root.pendingCommand !== row.command) {
            root.pendingCommand = row.command;
            root.refresh();
            return;
        }
        root.pendingRow = row;
        root.pendingAlternate = alternate === true;
        if (root.ui)
            root.ui.closeLauncher();
        root.closeTimer.restart();
    }

    function launchRow(row, alternate) {
        var index = root.results.indexOf(row);
        if (index >= 0)
            root.launch(index, alternate);
        else {
            root.pendingRow = row;
            root.pendingAlternate = alternate === true;
            if (root.ui)
                root.ui.closeLauncher();
            root.closeTimer.restart();
        }
    }

    function executePending() {
        var row = root.pendingRow;
        if (!row)
            return;
        var alternate = root.pendingAlternate;
        root.pendingRow = null;
        root.pendingAlternate = false;
        if (row.kind === "app") {
            root.bump("app:" + row.entry.id);
            root.launchApp(row.entry, alternate);
        } else if (row.kind === "window") {
            root.focusWindow(row.client);
        } else if (row.kind === "file") {
            root.openFile(row.path);
        } else if (row.kind === "settings" || row.kind === "action") {
            root.runCommand(row.command);
        } else if (row.kind === "web") {
            Quickshell.execDetached(["xdg-open", row.url]);
        } else if (row.kind === "calc") {
            root.copy(row.value);
        } else if (row.kind === "clip") {
            root.copyClip(row.clipId);
        } else if (row.kind === "command") {
            root.bump("cmd:" + row.command);
            if (alternate)
                root.runCommand([root.terminal, "-e", "bash", "-lc", row.command]);
            else
                root.runCommand(["bash", "-lc", row.command]);
        }
    }

    function launchApp(entry, terminal) {
        if (!entry)
            return;
        var command = entry.command ? Array.from(entry.command).map(function (value) {
            return String(value);
        }) : [];
        var useTerminal = terminal === true || entry.runInTerminal === true;
        if (useTerminal && command.length > 0) {
            Quickshell.execDetached([root.terminal, "-e"].concat(command));
        } else if (command.length > 0) {
            Quickshell.execDetached(command);
        } else {
            try {
                entry.execute();
            } catch (error) {}
        }
    }

    function launchDesktopAction(entry, action) {
        if (!entry || !action)
            return;
        var command = action.command ? Array.from(action.command).map(function (value) {
            return String(value);
        }) : [];
        if (command.length === 0)
            return;
        if (entry.runInTerminal === true)
            Quickshell.execDetached([root.terminal, "-e"].concat(command));
        else
            Quickshell.execDetached(command);
    }

    function runCommand(command) {
        if (!command || command.length === 0)
            return;
        Quickshell.execDetached(command);
    }

    function focusWindow(client) {
        if (!client || !client.address)
            return;
        Hyprland.dispatch('hl.dsp.focus({window=' + JSON.stringify("address:" + client.address) + '})');
    }

    function closeWindow(client) {
        if (!client || !client.address)
            return;
        Hyprland.dispatch('hl.dsp.window.close({window=' + JSON.stringify("address:" + client.address) + '})');
    }

    function openFile(path) {
        if (!path)
            return;
        Quickshell.execDetached(["xdg-open", path]);
    }

    function revealFile(path) {
        if (!path)
            return;
        Quickshell.execDetached(["xdg-open", Score.parentPath(path)]);
    }

    function copy(value) {
        if (value === undefined || value === null)
            return;
        Quickshell.execDetached(["wl-copy", String(value)]);
    }

    function copyClip(id) {
        if (!id)
            return;
        Quickshell.execDetached(["bash", "-lc", "cliphist decode " + String(id).replace(/[^0-9]/g, "") + " | wl-copy"]);
    }

    function deleteClip(id) {
        if (!id)
            return;
        Quickshell.execDetached(["bash", "-lc", "printf '%s\\n' " + String(id).replace(/[^0-9]/g, "") + " | cliphist delete"]);
        root.clipboardRows = root.clipboardRows.filter(function (item) {
            return String(item.id) !== String(id);
        });
        root.refresh();
    }

    function togglePin(entry) {
        if (!entry || !root.settings)
            return;
        var list = root.pinnedApps().slice();
        var index = list.indexOf(entry.id);
        if (index >= 0)
            list.splice(index, 1);
        else
            list.push(entry.id);
        root.settings.change("launcher_pinned_apps", list);
    }

    function hideApp(entry) {
        if (!entry || !root.settings)
            return;
        var list = root.hiddenApps().slice();
        if (list.indexOf(entry.id) < 0)
            list.push(entry.id);
        root.settings.change("launcher_hidden_apps", list);
    }

    function parseRecent(raw) {
        var rows = [];
        var pattern = /<bookmark[^>]*href="([^"]+)"[^>]*>([\s\S]*?)<\/bookmark>/g;
        var match;
        while ((match = pattern.exec(String(raw || ""))) !== null) {
            var href = match[1];
            if (href.indexOf("file://") !== 0)
                continue;
            var body = match[2];
            var path = href.slice(7);
            try {
                path = decodeURIComponent(path);
            } catch (error) {}
            var titleMatch = /<title>([\s\S]*?)<\/title>/.exec(body);
            var modifiedMatch = /<modified>([\s\S]*?)<\/modified>/.exec(body);
            var title = titleMatch ? root.xmlText(titleMatch[1]) : Score.baseName(path);
            rows.push({
                path: path,
                title: title || Score.baseName(path),
                modified: modifiedMatch ? root.xmlText(modifiedMatch[1]) : ""
            });
        }
        rows.sort(function (a, b) {
            return String(b.modified).localeCompare(String(a.modified));
        });
        root.recentFiles = rows.slice(0, 80);
        root.refresh();
    }

    function xmlText(value) {
        return String(value || "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&apos;/g, "'").replace(/&amp;/g, "&");
    }

    function fileTimerDone() {
        root.startFileSearch(root.searchText.trim());
    }

    function startFileSearch(text) {
        if (text.length === 0 || root.mode !== "files")
            return;
        if (fdProcess.running) {
            root.pendingFileText = text;
            return;
        }
        root.fileGeneration++;
        root.filesLoading = true;
        root.pendingFileText = "";
        var args = ["--color", "never", "--hidden", "--exclude", ".git", "--exclude", "node_modules", "--exclude", ".cache", "--exclude", "Trash", "--max-results", String(root.maxFiles()), text, root.home];
        // One process, one marker, one run at a time: the old mutable
        // generation field let a late result overwrite a newer search.
        fdProcess.command = ["/bin/sh", "-c", 'fd "$@" --type f; printf "\\036"; fd "$@" --type d', "fd"].concat(args);
        fdProcess.running = true;
    }

    function finishFileSearch() {
        root.filesLoading = false;
        if (root.pendingFileText.length > 0) {
            var next = root.pendingFileText;
            root.pendingFileText = "";
            root.startFileSearch(next);
            return;
        }
        if (root.opened)
            root.refresh(true);
    }

    function loadClipboard() {
        if (!root.opened || clipboardProcess.running)
            return;
        root.clipboardLoading = true;
        clipboardProcess.running = true;
    }

    function parseClipboard(raw) {
        var rows = [];
        var lines = String(raw || "").split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (!line)
                continue;
            var at = line.indexOf("\t");
            var id = at >= 0 ? line.slice(0, at) : "";
            var body = at >= 0 ? line.slice(at + 1) : line;
            if (!/^\d+$/.test(id))
                continue;
            rows.push({
                id: id,
                body: body,
                title: (body.split("\n")[0] || "Clipboard entry").slice(0, 160)
            });
        }
        root.clipboardRows = rows;
    }

    function calcTimerDone() {
        var expression = root.searchText.trim();
        if (expression.length === 0 || root.mode !== "calc")
            return;
        if (Calc.evaluate(expression) !== null) {
            root.calcExternal = "";
            root.calcExternalExpr = "";
            root.calcLoading = false;
            root.refresh(true);
            return;
        }
        if (root.calcExternalExpr === expression && root.calcExternal.length > 0)
            return;
        if (calcProcess.running) {
            root.pendingCalc = expression;
            return;
        }
        root.startCalc(expression);
    }

    function startCalc(expression) {
        root.runningCalc = expression;
        root.pendingCalc = "";
        root.calcLoading = true;
        root.refresh(true);
        calcProcess.runningExpression = expression;
        calcProcess.command = ["qalc", "-t", expression];
        calcProcess.running = true;
    }

    property Timer queryDebounce: Timer {
        interval: 45
        repeat: false
        onTriggered: root.refresh(true)
    }

    property Timer fileDebounce: Timer {
        interval: 140
        repeat: false
        onTriggered: root.fileTimerDone()
    }

    property Timer clipboardDebounce: Timer {
        interval: 90
        repeat: false
        onTriggered: root.loadClipboard()
    }

    property Timer calcDebounce: Timer {
        interval: 180
        repeat: false
        onTriggered: root.calcTimerDone()
    }

    property Timer closeTimer: Timer {
        interval: 120
        repeat: false
        onTriggered: root.executePending()
    }

    property Process fdProcess: Process {
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (root.mode !== "files" || root.searchText.trim().length === 0) {
                    root.fileRows = [];
                    root.dirRows = [];
                    return;
                }
                var parts = String(text || "").split("\x1e");
                function lines(value) {
                    var out = [];
                    var rows = String(value || "").split("\n");
                    for (var i = 0; i < rows.length; i++) {
                        var line = rows[i].trim();
                        if (line.length > 0)
                            out.push(line);
                    }
                    return out;
                }
                root.fileRows = lines(parts[0]);
                root.dirRows = lines(parts.length > 1 ? parts[1] : "");
            }
        }
        stderr: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.fileError = String(text || "").trim()
        }
        onExited: (code, status) => root.finishFileSearch()
    }

    property Process clipboardProcess: Process {
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.parseClipboard(text)
        }
        stderr: StdioCollector {
            waitForEnd: true
        }
        onExited: (code, status) => {
            root.clipboardLoading = false;
            root.clipboardLoaded = true;
            if (root.opened)
                root.refresh(true);
        }
    }

    property Process calcProcess: Process {
        property string runningExpression: ""
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                if (calcProcess.runningExpression !== root.searchText.trim() || root.mode !== "calc")
                    return;
                root.calcExternal = Calc.parseQalc(text) || "";
                root.calcExternalExpr = root.calcExternal.length > 0 ? calcProcess.runningExpression : "";
                root.calcLoading = false;
                root.refresh(true);
            }
        }
        stderr: StdioCollector {
            waitForEnd: true
        }
        onExited: (code, status) => {
            root.calcLoading = false;
            if (root.pendingCalc.length > 0) {
                root.calcTimerDone();
                return;
            }
            if (root.opened && root.mode === "calc")
                root.refresh(true);
        }
    }

    property FileView usageFile: FileView {
        path: root.statePath
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                var value = JSON.parse(text());
                root.usage = value && typeof value === "object" ? value : ({});
            } catch (error) {
                root.usage = ({});
            }
            root.usageLoaded = true;
            if (root.opened)
                root.refresh(true);
        }
    }

    property FileView recentView: FileView {
        path: root.home + "/.local/share/recently-used.xbel"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.parseRecent(text())
        onLoadFailed: root.parseRecent("")
    }

    property Connections appConnections: Connections {
        target: DesktopEntries
        ignoreUnknownSignals: true
        function onApplicationsChanged() {
            root.refreshApps();
            root.refreshSets();
            if (root.opened)
                root.refresh(true);
        }
    }

    property Connections settingsConnections: Connections {
        target: root.settings
        ignoreUnknownSignals: true
        function onDataChanged() {
            // Hidden-prewarmed launchers must not re-run the whole search for
            // every unrelated settings edit.
            root.refreshSets();
            if (!root.opened) {
                root.dirty = true;
                return;
            }
            root.refresh(true);
            root.scheduleAsync();
        }
    }

    property Connections desktopConnections: Connections {
        target: DesktopState
        ignoreUnknownSignals: true
        function onClientsChanged() {
            if (root.opened && (root.mode === "windows" || root.mode === "all"))
                root.refresh(true);
        }
    }

    Component.onCompleted: {
        root.refreshApps();
        root.refreshSets();
        root.refresh();
    }
}
