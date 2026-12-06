.pragma library

var modes = [
    { id: "all",       label: "All",        glyph: "\uf0c9", hint: "Apps first, then the rest" },
    { id: "apps",      label: "Apps",       glyph: "\uf1d8", hint: "Installed applications" },
    { id: "files",     label: "Files",      glyph: "\uf07b", hint: "@ query" },
    { id: "settings",  label: "Settings",   glyph: "\uf013", hint: ": query" },
    { id: "actions",   label: "Actions",    glyph: "\uf0ad", hint: "/ query" },
    { id: "windows",   label: "Windows",    glyph: "\uf2d0", hint: "# query" },
    { id: "web",       label: "Web",        glyph: "\uf0ac", hint: "? query" },
    { id: "calc",      label: "Calculator", glyph: "\uf1ec", hint: "= expression" },
    { id: "clipboard", label: "Clipboard",  glyph: "\uf0c5", hint: "; query" },
    { id: "commands",  label: "Commands",   glyph: "\uf120", hint: "> command" }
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
