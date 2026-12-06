.pragma library

var modes = [
    { id: "all",       label: "All",        glyph: "\uf0c9", hint: "Apps first, then the rest", help: "apps first, then windows, recent files, settings, actions, calculator and web" },
    { id: "apps",      label: "Apps",       glyph: "\uf1d8", hint: "Installed applications", help: "installed applications ranked by fuzzy match and launch frequency" },
    { id: "files",     label: "Files",      glyph: "\uf07b", hint: "@ query", help: "recent files by default; type to search the home folder with fd" },
    { id: "settings",  label: "Settings",   glyph: "\uf013", hint: ": query", help: "rice settings pages and system tools" },
    { id: "actions",   label: "Actions",    glyph: "\uf0ad", hint: "/ query", help: "lock, sleep, power, screenshot, wallpaper, settings and more" },
    { id: "windows",   label: "Windows",    glyph: "\uf2d0", hint: "# query", help: "open Hyprland windows by title or class" },
    { id: "web",       label: "Web",        glyph: "\uf0ac", hint: "? query", help: "web search; supports !g, !gh, !yt, !w, !npm and other bangs" },
    { id: "calc",      label: "Calculator", glyph: "\uf1ec", hint: "= expression", help: "arithmetic, powers and parentheses; qalc handles units and advanced expressions" },
    { id: "clipboard", label: "Clipboard",  glyph: "\uf0c5", hint: "; query", help: "cliphist history; Enter copies and Delete removes" },
    { id: "commands",  label: "Commands",   glyph: "\uf120", hint: "> command", help: "run an explicit shell command; Ctrl+Enter opens a terminal" }
]

var prefixes = [
    { prefix: "@", id: "files" },
    { prefix: ":", id: "settings" },
    { prefix: "/", id: "actions" },
    { prefix: "#", id: "windows" },
    { prefix: "?", id: "web" },
    { prefix: "=", id: "calc" },
    { prefix: ";", id: "clipboard" },
    { prefix: ">", id: "commands" }
]

function meta(id) {
    for (var i = 0; i < modes.length; i++)
        if (modes[i].id === id) return modes[i]
    return modes[0]
}

function route(text) {
    var s = String(text === undefined || text === null ? "" : text)
    for (var i = 0; i < prefixes.length; i++) {
        var item = prefixes[i]
        if (s.indexOf(item.prefix) === 0)
            return { id: item.id, prefix: item.prefix, query: s.slice(item.prefix.length).replace(/^\s+/, "") }
    }
    return { id: "all", prefix: "", query: s }
}

function scopeLabel(id) {
    return meta(id).label
}

function ids() {
    return modes.map(function (mode) { return mode.id })
}

function help(id) {
    return meta(id).help || ""
}

function hints() {
    return prefixes.map(function (item) {
        return { prefix: item.prefix, label: meta(item.id).label.toLowerCase() }
    })
}
