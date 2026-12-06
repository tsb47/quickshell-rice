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

// Both arguments must already be lower-case; avoids re-allocating strings for
// every entry on every keystroke.
function scoreLower(h, q) {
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

function matchScore(haystack, query) {
    return scoreLower(text(haystack), text(query))
}

function appHaystack(entry) {
    var parts = [entry.name || "", entry.genericName || "", entry.comment || ""]
    if (entry.keywords) parts = parts.concat(Array.isArray(entry.keywords) ? entry.keywords : [entry.keywords])
    if (entry.categories) parts = parts.concat(Array.isArray(entry.categories) ? entry.categories : [entry.categories])
    return parts.join(" ")
}

// Build the cached, lower-cased index once per application list change.
function index(entries) {
    var out = []
    for (var i = 0; i < entries.length; i++) {
        var entry = entries[i]
        if (!entry || entry.noDisplay || !entry.name) continue
        out.push({
            entry: entry,
            nameLower: text(entry.name),
            hayLower: text(appHaystack(entry))
        })
    }
    return out
}

function usageCount(usage, key) {
    var value = usage ? usage[key] : 0
    return typeof value === "number" && isFinite(value) ? value : 0
}

function better(a, b) {
    if (a.score !== b.score) return a.score < b.score
    return a.nameLower < b.nameLower
}

// Top-k selection instead of sorting every application on every keystroke.
function rank(indexed, query, usage, pins, hides, limit) {
    var q = text(query).trim()
    var cap = Math.max(1, Number(limit) || 1000)
    var rows = []
    for (var i = 0; i < indexed.length; i++) {
        var item = indexed[i]
        var entry = item.entry
        if (hides && hides[entry.id]) continue
        var score = 0
        if (q.length > 0) {
            score = Math.min(scoreLower(item.nameLower, q), scoreLower(item.hayLower, q))
            if (score >= 99) continue
        }
        var isPinned = !!(pins && pins[entry.id])
        var count = usageCount(usage, "app:" + entry.id)
        if (q.length === 0) {
            score = (isPinned ? -1000 : 0) - Math.min(30, Math.log(1 + count) * 4) + item.nameLower.length * 0.0001
        } else {
            if (isPinned) score -= 50
            score -= Math.min(20, Math.log(1 + count) * 4)
        }
        var row = { entry: entry, score: score, pinned: isPinned, usage: count, nameLower: item.nameLower }
        var at = rows.length
        while (at > 0 && better(row, rows[at - 1])) at--
        rows.splice(at, 0, row)
        if (rows.length > cap) rows.pop()
    }
    return rows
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
