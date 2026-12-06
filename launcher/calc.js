.pragma library

function evaluate(source) {
    var s = String(source === undefined || source === null ? "" : source).replace(/\s+/g, "")
    if (s.length === 0) return null
    var i = 0

    function peek() { return i < s.length ? s.charAt(i) : "" }

    function parseExpression() {
        var value = parseTerm()
        while (peek() === "+" || peek() === "-") {
            var op = peek()
            i++
            var right = parseTerm()
            value = op === "+" ? value + right : value - right
        }
        return value
    }

    function parseTerm() {
        var value = parsePower()
        while (peek() === "*" || peek() === "/" || peek() === "%") {
            var op = peek()
            i++
            var right = parsePower()
            if (op === "*") value *= right
            else if (op === "/") value /= right
            else value %= right
        }
        return value
    }

    function parsePower() {
        var value = parseUnary()
        if (peek() === "^") {
            i++
            value = Math.pow(value, parsePower())
        }
        return value
    }

    function parseUnary() {
        if (peek() === "+") { i++; return parseUnary() }
        if (peek() === "-") { i++; return -parseUnary() }
        return parseAtom()
    }

    function parseAtom() {
        if (peek() === "(") {
            i++
            var value = parseExpression()
            if (peek() !== ")") throw new Error("unbalanced")
            i++
            return value
        }
        var start = i
        while (i < s.length && /[0-9.]/.test(s.charAt(i))) i++
        if (start === i) throw new Error("expected number")
        var number = Number(s.slice(start, i))
        if (!isFinite(number)) throw new Error("bad number")
        return number
    }

    try {
        var result = parseExpression()
        if (i !== s.length || !isFinite(result)) return null
        var rounded = Number(result.toPrecision(12))
        return String(rounded)
    } catch (error) {
        return null
    }
}

function looksNumeric(text) {
    var s = String(text === undefined || text === null ? "" : text).replace(/^\s+/, "")
    if (s.length === 0) return false
    return /^(?:\d|\.\d|[+\-](?:\d|\.\d|\()|\()/.test(s)
}

function needsQalc(text) {
    var s = String(text === undefined || text === null ? "" : text).trim()
    if (s.length === 0) return false
    return /[a-zA-Z]/.test(s)
}

function parseQalc(raw) {
    if (raw === undefined || raw === null) return null
    var lines = String(raw).split("\n").map(function (line) { return line.trim() }).filter(function (line) { return line.length > 0 })
    if (lines.length === 0) return null
    var value = lines[lines.length - 1].replace(/^[=\u2248]\s*/, "").trim()
    return value.length > 0 ? value : null
}
