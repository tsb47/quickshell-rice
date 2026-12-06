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
            out = out.concat(root.appResults(text, text.length === 0 ? Math.min(8, limit) : Math.min(6, limit)));
            if (text.length > 0 && root.providerEnabled("windows"))
                out = out.concat(root.windowResults(text, 3));
            if (root.providerEnabled("files") && root.data("launcher_show_recent_files", true) === true && text.length > 1)
                out = out.concat(root.recentResults(text, 3));
            if (text.length > 0 && root.providerEnabled("settings"))
                out = out.concat(root.settingsResults(text, 3));
            if (text.length > 0 && root.providerEnabled("actions"))
                out = out.concat(root.actionResults(text, 3));
            if (text.length === 0) {
                if (root.providerEnabled("files") && root.data("launcher_show_recent_files", true) === true)
                    out = out.concat(root.recentResults("", 4));
                if (root.providerEnabled("actions"))
                    out = out.concat(root.actionResults("", 5));
            }
            if (text.length > 0 && root.providerEnabled("calc")) {
                var calc = root.inlineCalc(text);
                if (calc)
                    out.push(calc);
            }
            if (text.length > 0 && root.providerEnabled("web")) {
                var web = root.webResult(text);
                if (web)
                    out.push(web);
            }
        } else if (mode === "apps") {
            out = root.appResults(text, limit);
        } else if (mode === "files") {
            out = root.fileResults(text, limit);
        } else if (mode === "settings") {
            out = root.settingsResults(text, limit);
        } else if (mode === "actions") {
            out = root.actionResults(text, limit);
        } else if (mode === "windows") {
            out = root.windowResults(text, limit);
        } else if (mode === "web") {
            if (text.length > 0) {
                var onlyWeb = root.webResult(text);
                if (onlyWeb)
                    out.push(onlyWeb);
            }
        } else if (mode === "calc") {
            out = root.calcResults(text);
        } else if (mode === "clipboard") {
            out = root.clipboardResults(text, limit);
        } else if (mode === "commands") {
            out = root.commandResults(text, limit);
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

    function appResults(text, limit) {
        if (!root.providerEnabled("apps"))
            return [];
        var ranked = Score.rank(root.appIndex, text, root.usage, root.appPins, root.appHides, limit);
        var rows = [];
        for (var i = 0; i < ranked.length && rows.length < limit; i++)
            rows.push(root.appRow(ranked[i].entry));
        return rows;
    }

    function appRow(entry) {
        var subtitle = entry.genericName && entry.genericName.length > 0 ? entry.genericName : (entry.comment && entry.comment.length > 0 ? entry.comment : "Application");
        return {
            key: "app:" + entry.id,
            kind: "app",
            section: "Apps",
            title: entry.name || entry.id || "Application",
            subtitle: subtitle,
            iconSource: root.iconsEnabled ? root.iconPath(entry.icon || "") : "",
            glyph: "\uf0c9",
            entry: entry,
            actions: root.appActions(entry)
        };
    }

    function appActions(entry) {
        if (root.actionCache[entry.id])
            return root.actionCache[entry.id];
        var pin = root.pinnedApps().indexOf(entry.id) >= 0;
        var actions = [
            {
                id: "launch",
                name: "Launch",
                glyph: "\uf04b"
            }
        ];
        if (!entry.runInTerminal)
            actions.push({
                id: "terminal",
                name: "Launch in terminal",
                glyph: "\uf120"
            });
        actions.push({
            id: pin ? "unpin" : "pin",
            name: pin ? "Unpin" : "Pin to top",
            glyph: "\uf08d"
        });
        actions.push({
            id: "hide",
            name: "Hide application",
            glyph: "\uf070"
        });
        var source = entry.actions || [];
        for (var i = 0; i < source.length; i++) {
            var action = source[i];
            if (!action || !action.id)
                continue;
            actions.push({
                id: "desktop:" + action.id,
                name: action.name || action.id,
                glyph: "\uf013",
                desktopAction: action
            });
        }
        root.actionCache[entry.id] = actions;
        return actions;
    }

    function windowResults(text, limit) {
        if (!root.providerEnabled("windows"))
            return [];
        var clients = DesktopState.clients || [];
        var q = text.toLowerCase();
        var ranked = [];
        for (var i = 0; i < clients.length; i++) {
            var client = clients[i];
            if (!client)
                continue;
            var title = String(client.title || client.class || "Window");
            var score = Score.matchScore(title + " " + String(client.class || ""), q);
            if (q.length > 0 && score >= 99)
                continue;
            if (q.length === 0)
                score = Number(client.focusHistoryID || 0) * 0.01;
            ranked.push({
                client: client,
                score: score
            });
        }
        ranked.sort(function (a, b) {
            return a.score - b.score;
        });
        var rows = [];
        for (var j = 0; j < ranked.length && rows.length < limit; j++) {
            var c = ranked[j].client;
            rows.push({
                key: "window:" + c.address,
                kind: "window",
                section: "Windows",
                title: c.title || c.class || "Window",
                subtitle: (c.class || "Window") + (c.workspace && c.workspace.id ? " · workspace " + c.workspace.id : ""),
                glyph: "\uf2d0",
                client: c,
                actions: [
                    {
                        id: "focus",
                        name: "Focus window",
                        glyph: "\uf245"
                    },
                    {
                        id: "close",
                        name: "Close window",
                        glyph: "\uf00d"
                    }
                ]
            });
        }
        return rows;
    }

    function recentResults(text, limit) {
        var q = text.toLowerCase();
        var rows = [];
        for (var i = 0; i < root.recentFiles.length && rows.length < limit; i++) {
            var file = root.recentFiles[i];
            if (q.length > 0 && Score.matchScore((file.title || "") + " " + (file.path || ""), q) >= 99)
                continue;
            rows.push(root.fileRow(file.path, "Recent files", file.title));
        }
        return rows;
    }

    function fileResults(text, limit) {
        var rows = [];
        if (text.length === 0)
            return root.recentResults("", limit);
        var seen = ({});
        for (var i = 0; i < root.fileRows.length && rows.length < limit; i++) {
            var path = root.fileRows[i];
            seen[path] = true;
            rows.push(root.fileRow(path, "Files", "", false));
        }
        for (var d = 0; d < root.dirRows.length && rows.length < limit; d++) {
            var folder = root.dirRows[d];
            seen[folder] = true;
            rows.push(root.fileRow(folder, "Folders", "", true));
        }
        for (var j = 0; j < root.recentFiles.length && rows.length < limit; j++) {
            var file = root.recentFiles[j];
            if (seen[file.path])
                continue;
            if (Score.matchScore((file.title || "") + " " + (file.path || ""), text) >= 99)
                continue;
            rows.push(root.fileRow(file.path, "Recent files", file.title));
        }
        return rows;
    }

    function fileRow(path, section, title, directory) {
        var clean = String(path || "").replace(/\/+$/, "");
        // fd reports folders without a trailing slash, so the type comes from
        // the second search pass rather than a string heuristic.
        var isDir = directory === true || (directory === undefined && String(path || "").slice(-1) === "/");
        var name = title && title.length > 0 ? title : (Score.baseName(clean) || clean);
        return {
            key: "file:" + path,
            kind: "file",
            section: section || "Files",
            title: name,
            subtitle: Score.shortPath(isDir ? clean : Score.parentPath(clean), root.home),
            glyph: isDir ? "\uf07b" : "\uf15b",
            path: clean,
            isDir: isDir,
            actions: [
                {
                    id: "open",
                    name: isDir ? "Open folder" : "Open file",
                    glyph: "\uf08e"
                },
                {
                    id: "reveal",
                    name: "Reveal in file manager",
                    glyph: "\uf07c"
                },
                {
                    id: "copyPath",
                    name: "Copy path",
                    glyph: "\uf0c5"
                }
            ]
        };
    }

    function settingsResults(text, limit) {
        if (!root.providerEnabled("settings"))
            return [];
        var q = text.toLowerCase();
        var rows = [];
        for (var i = 0; i < SettingsIndex.pages.length && rows.length < limit; i++) {
            var page = SettingsIndex.pages[i];
            var haystack = (page.label + " " + (page.keywords || "")).toLowerCase();
            if (q.length > 0 && Score.matchScore(haystack, q) >= 99)
                continue;
            var design = page.design === true;
            var pageId = design ? page.id.slice(7) : page.id;
            rows.push({
                key: "setting:" + page.id,
                kind: "settings",
                section: "Settings",
                title: page.label,
                subtitle: design ? "Desktop design" : "Rice settings",
                glyph: design ? "\uf1fc" : "\uf013",
                command: ["qs", "-p", root.shellPath, "ipc", "call", "rice", design ? "design" : "configure", pageId],
                actions: [
                    {
                        id: "run",
                        name: "Open settings",
                        glyph: "\uf08e"
                    },
                    {
                        id: "copy",
                        name: "Copy name",
                        glyph: "\uf0c5"
                    }
                ],
                copyText: page.label
            });
        }
        var tools = root.systemTools();
        var seenTitles = ({});
        for (var s = 0; s < rows.length; s++)
            seenTitles[String(rows[s].title).toLowerCase()] = true;
        for (var j = 0; j < tools.length && rows.length < limit; j++) {
            var tool = tools[j];
            if (seenTitles[String(tool.title).toLowerCase()])
                continue;
            var hay = (tool.title + " " + tool.keywords).toLowerCase();
            if (q.length > 0 && Score.matchScore(hay, q) >= 99)
                continue;
            rows.push({
                key: "tool:" + tool.id,
                kind: "settings",
                section: "Settings",
                title: tool.title,
                subtitle: "System tool",
                glyph: tool.glyph || "\uf013",
                command: tool.command,
                actions: [
                    {
                        id: "run",
                        name: "Open tool",
                        glyph: "\uf08e"
                    },
                    {
                        id: "copy",
                        name: "Copy name",
                        glyph: "\uf0c5"
                    }
                ],
                copyText: tool.title
            });
        }
        return rows;
    }

    readonly property var systemToolRows: [
        {
            id: "bluetooth",
            title: "Bluetooth devices",
            keywords: "pair headset mouse keyboard adapter",
            glyph: "\uf293",
            command: ["blueman-manager"]
        },
        {
            id: "network",
            title: "Network connections",
            keywords: "wifi ethernet vpn proxy",
            glyph: "\uf1eb",
            command: ["nm-connection-editor"]
        },
        {
            id: "audio",
            title: "Audio mixer",
            keywords: "volume microphone output input routes",
            glyph: "\uf028",
            command: ["pavucontrol"]
        }
    ]
    function systemTools() {
        return root.systemToolRows;
    }

    function actionResults(text, limit) {
        if (!root.providerEnabled("actions"))
            return [];
        var q = text.toLowerCase();
        var rows = [];
        for (var i = 0; i < root.actions.length && rows.length < limit; i++) {
            var action = root.actions[i];
            var hay = (action.title + " " + (action.keywords || "")).toLowerCase();
            if (q.length > 0 && hay.indexOf(q) < 0 && Score.matchScore(hay, q) >= 99)
                continue;
            rows.push({
                key: "action:" + action.id,
                kind: "action",
                section: "Actions",
                title: action.title,
                subtitle: action.subtitle || "Desktop action",
                glyph: action.glyph || "\uf0ad",
                command: action.command,
                actions: [
                    {
                        id: "run",
                        name: "Run action",
                        glyph: "\uf04b"
                    },
                    {
                        id: "copy",
                        name: "Copy label",
                        glyph: "\uf0c5"
                    }
                ],
                copyText: action.title
            });
        }
        return rows;
    }

    readonly property var actions: [
        {
            id: "settings",
            title: "System settings",
            subtitle: "Open rice settings",
            glyph: "\uf013",
            keywords: "preferences configure",
            command: ["qs", "-p", root.shellPath, "ipc", "call", "rice", "settings"]
        },
        {
            id: "design",
            title: "Desktop design",
            subtitle: "Wallpaper, colours, bar, launcher",
            glyph: "\uf1fc",
            keywords: "theme stage appearance",
            command: ["qs", "-p", root.shellPath, "ipc", "call", "rice", "stage"]
        },
        {
            id: "wallpapers",
            title: "Wallpapers",
            subtitle: "Open the wallpaper gallery",
            glyph: "\uf03e",
            keywords: "background image",
            command: ["qs", "-p", root.shellPath, "ipc", "call", "rice", "wallpapers"]
        },
        {
            id: "launcher-settings",
            title: "Launcher settings",
            subtitle: "Runner appearance and providers",
            glyph: "\uf085",
            keywords: "runner search providers",
            command: ["qs", "-p", root.shellPath, "ipc", "call", "rice", "design", "launcher"]
        },
        {
            id: "lock",
            title: "Lock screen",
            subtitle: "Lock the session",
            glyph: "\uf023",
            keywords: "security lock",
            command: [Paths.helper("rice-lock"), "lock"]
        },
        {
            id: "sleep",
            title: "Sleep",
            subtitle: "Suspend the machine",
            glyph: "\uf186",
            keywords: "suspend hibernate",
            command: ["systemctl", "suspend"]
        },
        {
            id: "logout",
            title: "Log out",
            subtitle: "End the session",
            glyph: "\uf2f5",
            keywords: "exit session",
            command: ["hyprctl", "dispatch", "hl.dsp.exit()"]
        },
        {
            id: "reboot",
            title: "Restart",
            subtitle: "Reboot the machine",
            glyph: "\uf021",
            keywords: "reboot power",
            command: ["systemctl", "reboot"]
        },
        {
            id: "poweroff",
            title: "Shut down",
            subtitle: "Power off the machine",
            glyph: "\uf011",
            keywords: "power off shutdown",
            command: ["systemctl", "poweroff"]
        },
        {
            id: "screenshot-region",
            title: "Screenshot region",
            subtitle: "Capture an area",
            glyph: "\uf03c",
            keywords: "capture image area",
            command: [Paths.helper("rice-screenshot"), "region"]
        },
        {
            id: "screenshot-full",
            title: "Screenshot full screen",
            subtitle: "Capture the whole display",
            glyph: "\uf108",
            keywords: "capture image screen",
            command: [Paths.helper("rice-screenshot"), "full"]
        },
        {
            id: "dnd",
            title: "Toggle Do Not Disturb",
            subtitle: "Silence notifications",
            glyph: "\uf1f7",
            keywords: "notifications quiet mute",
            command: ["swaync-client", "-d"]
        },
        {
            id: "reload-hypr",
            title: "Reload Hyprland",
            subtitle: "Re-read the compositor config",
            glyph: "\uf01e",
            keywords: "compositor refresh",
            command: ["hyprctl", "reload"]
        },
        {
            id: "config",
            title: "Open rice config",
            subtitle: "Quickshell configuration folder",
            glyph: "\uf07b",
            keywords: "files quickshell qml",
            command: ["xdg-open", root.shellPath]
        }
    ]

    function inlineCalc(text) {
        if (!Calc.looksNumeric(text))
            return null;
        var value = Calc.evaluate(text);
        if (value === null)
            return null;
        return root.calcRow(text, value, false);
    }

    function calcResults(text) {
        var expr = text.trim();
        if (expr.length === 0)
            return [];
        var local = Calc.evaluate(expr);
        if (local !== null)
            return [root.calcRow(expr, local, false)];
        if (root.calcExternalExpr === expr && root.calcExternal.length > 0)
            return [root.calcRow(expr, root.calcExternal, true)];
        if (root.calcLoading)
            return [
                {
                    key: "calc:loading",
                    kind: "hint",
                    section: "Calculator",
                    title: "Calculating…",
                    subtitle: expr,
                    glyph: "\uf1ec",
                    actions: []
                }
            ];
        return [
            {
                key: "calc:hint",
                kind: "hint",
                section: "Calculator",
                title: "No calculation",
                subtitle: "Try 2+2, 12 km to mi, or 2^10",
                glyph: "\uf1ec",
                actions: []
            }
        ];
    }

    function calcRow(expr, value, external) {
        return {
            key: "calc:" + expr,
            kind: "calc",
            section: "Calculator",
            title: value,
            subtitle: "= " + expr + (external ? "  ·  qalc" : ""),
            glyph: "\uf1ec",
            value: value,
            expression: expr,
            actions: [
                {
                    id: "copy",
                    name: "Copy result",
                    glyph: "\uf0c5"
                },
                {
                    id: "copyExpression",
                    name: "Copy expression",
                    glyph: "\uf121"
                }
            ],
            copyText: value
        };
    }

    function webResult(text) {
        var q = text.trim();
        if (q.length === 0)
            return null;
        var resolved = Web.resolve(q, root.webEngine());
        return {
            key: "web:" + resolved.url,
            kind: "web",
            section: "Web",
            title: "Search the web for “" + resolved.query + "”",
            subtitle: resolved.engine.name,
            glyph: "\uf0ac",
            url: resolved.url,
            actions: [
                {
                    id: "open",
                    name: "Open in browser",
                    glyph: "\uf08e"
                },
                {
                    id: "copy",
                    name: "Copy URL",
                    glyph: "\uf0c5"
                }
            ],
            copyText: resolved.url
        };
    }

    function clipboardResults(text, limit) {
        if (!root.providerEnabled("clipboard"))
            return [];
        var q = text.trim().toLowerCase();
        var rows = [];
        for (var i = 0; i < root.clipboardRows.length && rows.length < limit; i++) {
            var item = root.clipboardRows[i];
            var hay = (item.title + " " + item.body).toLowerCase();
            if (q.length > 0 && hay.indexOf(q) < 0 && Score.matchScore(hay, q) >= 99)
                continue;
            rows.push({
                key: "clip:" + item.id,
                kind: "clip",
                section: "Clipboard",
                title: item.title,
                subtitle: "Clipboard entry",
                glyph: "\uf0c5",
                clipId: item.id,
                body: item.body,
                actions: [
                    {
                        id: "copy",
                        name: "Copy entry",
                        glyph: "\uf0c5"
                    },
                    {
                        id: "delete",
                        name: "Delete entry",
                        glyph: "\uf1f8"
                    }
                ],
                copyText: item.body
            });
        }
        return rows;
    }

    readonly property var commandHistory: {
        var out = [];
        var keys = Object.keys(root.usage || {});
        for (var i = 0; i < keys.length; i++) {
            if (keys[i].indexOf("cmd:") === 0)
                out.push(keys[i].slice(4));
        }
        out.sort(function (a, b) {
            return (root.usage["cmd:" + b] || 0) - (root.usage["cmd:" + a] || 0);
        });
        return out;
    }

    function commandResults(text, limit) {
        if (!root.providerEnabled("commands"))
            return [];
        var command = text.trim();
        var rows = [];
        if (command.length > 0) {
            var waiting = root.commandConfirm && root.pendingCommand === command;
            rows.push({
                key: "command:" + command,
                kind: "command",
                section: "Commands",
                title: (waiting ? "Confirm: " : "Run: ") + command,
                subtitle: waiting ? "Press Enter again to run in the shell" : "Shell command · Enter to run",
                glyph: "\uf120",
                command: command,
                actions: [
                    {
                        id: "run",
                        name: "Run command",
                        glyph: "\uf04b"
                    },
                    {
                        id: "terminal",
                        name: "Run in terminal",
                        glyph: "\uf120"
                    },
                    {
                        id: "copy",
                        name: "Copy command",
                        glyph: "\uf0c5"
                    }
                ],
                copyText: command
            });
        }
        var history = [];
        var cached = root.commandHistory;
        for (var i = 0; i < cached.length; i++) {
            var value = cached[i];
            if (command.length > 0 && value !== command && value.toLowerCase().indexOf(command.toLowerCase()) < 0)
                continue;
            history.push(value);
        }
        for (var j = 0; j < history.length && rows.length < limit; j++) {
            if (history[j] === command)
                continue;
            rows.push({
                key: "command-history:" + history[j],
                kind: "command",
                section: "Recent commands",
                title: history[j],
                subtitle: "Recent command",
                glyph: "\uf120",
                command: history[j],
                actions: [
                    {
                        id: "run",
                        name: "Run command",
                        glyph: "\uf04b"
                    },
                    {
                        id: "terminal",
                        name: "Run in terminal",
                        glyph: "\uf120"
                    },
                    {
                        id: "copy",
                        name: "Copy command",
                        glyph: "\uf0c5"
                    }
                ],
                copyText: history[j]
            });
        }
        return rows;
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
        var args = ["fd", "--color", "never", "--hidden", "--exclude", ".git", "--exclude", "node_modules", "--exclude", ".cache", "--exclude", "Trash", "--max-results", String(root.maxFiles()), text, root.home];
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
