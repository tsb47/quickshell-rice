.pragma library

function text(value) {
    return String(value === undefined || value === null ? "" : value).toLowerCase()
}

function subsequence(haystack, needle) {
    if (needle.length === 0) return 0
    var h = 0, n = 0, first = -1, last = -1
    while (h < haystack.length && n < needle.length) {
        if (haystack.charAt(h) === needle.charAt(n)) {
            if (first < 0) first = h
            last = h
            n++
        }
        h++
    }
    if (n !== needle.length) return -1
    return (last - first) - needle.length + (first * 0.01)
}

function matchScore(haystack, query) {
    var h = text(haystack)
    var q = text(query)
    if (q.length === 0) return 0
    if (h === q) return 0
    if (h.indexOf(q) === 0) return 1
    var words = h.split(/[\s\-_./:]+/)
    for (var i = 0; i < words.length; i++)
        if (words[i].indexOf(q) === 0) return 2 + i * 0.001
    var at = h.indexOf(q)
    if (at >= 0) return 3 + at * 0.001
    var gap = subsequence(h, q)
    if (gap >= 0) return 4 + gap * 0.001
    return 99
}

function appHaystack(entry) {
    var parts = [entry.name || "", entry.genericName || "", entry.comment || ""]
    if (entry.keywords) parts = parts.concat(Array.isArray(entry.keywords) ? entry.keywords : [entry.keywords])
    if (entry.categories) parts = parts.concat(Array.isArray(entry.categories) ? entry.categories : [entry.categories])
    return parts.join(" ")
}

function usageCount(usage, key) {
    var value = usage ? usage[key] : 0
    return typeof value === "number" && isFinite(value) ? value : 0
}

function rank(entries, query, usage, pinned, hidden) {
    var q = text(query).trim()
    var pins = pinned || []
    var hides = hidden || []
    var rows = []
    for (var i = 0; i < entries.length; i++) {
        var entry = entries[i]
        if (!entry || entry.noDisplay || !entry.name) continue
        if (hides.indexOf(entry.id) >= 0) continue
        var nameScore = matchScore(entry.name, q)
        var fullScore = matchScore(appHaystack(entry), q)
        var score = Math.min(nameScore, fullScore)
        if (q.length > 0 && score >= 99) continue
        var isPinned = pins.indexOf(entry.id) >= 0
        var count = usageCount(usage, "app:" + entry.id)
        if (q.length === 0) {
            score = (isPinned ? -1000 : 0) - Math.min(30, Math.log(1 + count) * 4) + (entry.name || "").length * 0.0001
        } else {
            if (isPinned) score -= 50
            score -= Math.min(20, Math.log(1 + count) * 4)
        }
        rows.push({ entry: entry, score: score, pinned: isPinned, usage: count })
    }
    rows.sort(function (a, b) {
        if (a.score !== b.score) return a.score - b.score
        return text(a.entry.name).localeCompare(text(b.entry.name))
    })
    return rows
}

function matches(value, query) {
    return matchScore(value, query) < 99
}

function shortPath(path, home) {
    var p = String(path || "")
    var h = String(home || "")
    if (h.length > 0 && p.indexOf(h) === 0) return "~" + p.slice(h.length)
    return p
}

function baseName(path) {
    var p = String(path || "").replace(/\/+$/, "")
    var at = p.lastIndexOf("/")
    return at >= 0 ? p.slice(at + 1) : p
}

function parentPath(path) {
    var p = String(path || "").replace(/\/+$/, "")
    var at = p.lastIndexOf("/")
    return at > 0 ? p.slice(0, at) : "/"
}
