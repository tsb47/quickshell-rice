import QtQuick
import "launcher/score.js" as Score
import "launcher/calc.js" as Calc
import "launcher/web.js" as Web
import "SettingsIndex.js" as SettingsIndex

// Row builders for every launcher provider. State stays in LauncherState; this
// object only formats rows and actions, which keeps the search state machine
// independent from the catalogue formatting.
QtObject {
    id: providers
    property var owner: null

    function appResults(text, limit) {
        if (!owner.providerEnabled("apps"))
            return [];
        var ranked = Score.rank(owner.appIndex, text, owner.usage, owner.appPins, owner.appHides, limit);
        var rows = [];
        for (var i = 0; i < ranked.length && rows.length < limit; i++)
            rows.push(appRow(ranked[i].entry));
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
            iconSource: owner.iconsEnabled ? owner.iconPath(entry.icon || "") : "",
            glyph: "\uf0c9",
            entry: entry,
            actions: appActions(entry)
        };
    }

    function appActions(entry) {
        if (owner.actionCache[entry.id])
            return owner.actionCache[entry.id];
        var pin = owner.pinnedApps().indexOf(entry.id) >= 0;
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
        owner.actionCache[entry.id] = actions;
        return actions;
    }

    function windowResults(text, limit) {
        if (!owner.providerEnabled("windows"))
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
        for (var i = 0; i < owner.recentFiles.length && rows.length < limit; i++) {
            var file = owner.recentFiles[i];
            if (q.length > 0 && Score.matchScore((file.title || "") + " " + (file.path || ""), q) >= 99)
                continue;
            rows.push(fileRow(file.path, "Recent files", file.title));
        }
        return rows;
    }

    function fileResults(text, limit) {
        var rows = [];
        if (text.length === 0)
            return recentResults("", limit);
        var seen = ({});
        for (var i = 0; i < owner.fileRows.length && rows.length < limit; i++) {
            var path = owner.fileRows[i];
            seen[path] = true;
            rows.push(fileRow(path, "Files", "", false));
        }
        for (var d = 0; d < owner.dirRows.length && rows.length < limit; d++) {
            var folder = owner.dirRows[d];
            seen[folder] = true;
            rows.push(fileRow(folder, "Folders", "", true));
        }
        for (var j = 0; j < owner.recentFiles.length && rows.length < limit; j++) {
            var file = owner.recentFiles[j];
            if (seen[file.path])
                continue;
            if (Score.matchScore((file.title || "") + " " + (file.path || ""), text) >= 99)
                continue;
            rows.push(fileRow(file.path, "Recent files", file.title));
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
            subtitle: Score.shortPath(isDir ? clean : Score.parentPath(clean), owner.home),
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
        if (!owner.providerEnabled("settings"))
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
                command: ["qs", "-p", owner.shellPath, "ipc", "call", "rice", design ? "design" : "configure", pageId],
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
        var tools = systemTools();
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
        return systemToolRows;
    }

    function actionResults(text, limit) {
        if (!owner.providerEnabled("actions"))
            return [];
        var q = text.toLowerCase();
        var rows = [];
        for (var i = 0; i < actions.length && rows.length < limit; i++) {
            var action = actions[i];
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
            command: ["qs", "-p", owner.shellPath, "ipc", "call", "rice", "settings"]
        },
        {
            id: "design",
            title: "Desktop design",
            subtitle: "Wallpaper, colours, bar, launcher",
            glyph: "\uf1fc",
            keywords: "theme stage appearance",
            command: ["qs", "-p", owner.shellPath, "ipc", "call", "rice", "stage"]
        },
        {
            id: "wallpapers",
            title: "Wallpapers",
            subtitle: "Open the wallpaper gallery",
            glyph: "\uf03e",
            keywords: "background image",
            command: ["qs", "-p", owner.shellPath, "ipc", "call", "rice", "wallpapers"]
        },
        {
            id: "launcher-settings",
            title: "Launcher settings",
            subtitle: "Runner appearance and providers",
            glyph: "\uf085",
            keywords: "runner search providers",
            command: ["qs", "-p", owner.shellPath, "ipc", "call", "rice", "design", "launcher"]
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
            command: ["xdg-open", owner.shellPath]
        }
    ]

    function inlineCalc(text) {
        if (!Calc.looksNumeric(text))
            return null;
        var value = Calc.evaluate(text);
        if (value === null)
            return null;
        return calcRow(text, value, false);
    }

    function calcResults(text) {
        var expr = text.trim();
        if (expr.length === 0)
            return [];
        var local = Calc.evaluate(expr);
        if (local !== null)
            return [calcRow(expr, local, false)];
        if (owner.calcExternalExpr === expr && owner.calcExternal.length > 0)
            return [calcRow(expr, owner.calcExternal, true)];
        if (owner.calcLoading)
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
        var resolved = Web.resolve(q, owner.webEngine());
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
        if (!owner.providerEnabled("clipboard"))
            return [];
        var q = text.trim().toLowerCase();
        var rows = [];
        for (var i = 0; i < owner.clipboardRows.length && rows.length < limit; i++) {
            var item = owner.clipboardRows[i];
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
        var keys = Object.keys(owner.usage || {});
        for (var i = 0; i < keys.length; i++) {
            if (keys[i].indexOf("cmd:") === 0)
                out.push(keys[i].slice(4));
        }
        out.sort(function (a, b) {
            return (owner.usage["cmd:" + b] || 0) - (owner.usage["cmd:" + a] || 0);
        });
        return out;
    }

    function commandResults(text, limit) {
        if (!owner.providerEnabled("commands"))
            return [];
        var command = text.trim();
        var rows = [];
        if (command.length > 0) {
            var waiting = owner.commandConfirm && owner.pendingCommand === command;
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
        var cached = commandHistory;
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
}
