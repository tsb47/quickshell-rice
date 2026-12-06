.pragma library

var engines = {
    ddg: { name: "DuckDuckGo", url: "https://duckduckgo.com/?q=" },
    g:   { name: "Google",     url: "https://www.google.com/search?q=" },
    yt:  { name: "YouTube",    url: "https://www.youtube.com/results?search_query=" },
    gh:  { name: "GitHub",     url: "https://github.com/search?q=" },
    w:   { name: "Wikipedia",  url: "https://en.wikipedia.org/w/index.php?search=" },
    npm: { name: "npm",        url: "https://www.npmjs.com/search?q=" },
    aur: { name: "AUR",        url: "https://aur.archlinux.org/packages?K=" },
    maps:{ name: "OpenStreetMap", url: "https://www.openstreetmap.org/search?query=" }
}

function parseBang(text) {
    var s = String(text === undefined || text === null ? "" : text).trim()
    var match = s.match(/^!(\S+)\s*(.*)$/)
    if (match) return { bang: match[1].toLowerCase(), query: match[2] }
    return { bang: "", query: s }
}

function resolve(text, defaultKey) {
    var parsed = parseBang(text)
    var key = parsed.bang && engines[parsed.bang] ? parsed.bang : (defaultKey || "ddg")
    if (!engines[key]) key = "ddg"
    var query = parsed.bang && engines[parsed.bang] ? parsed.query : String(text === undefined || text === null ? "" : text).trim()
    return { key: key, engine: engines[key], query: query, url: engines[key].url + encodeURIComponent(query) }
}
