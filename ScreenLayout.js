.pragma library

function dimensions(screen) {
    const match = /^(\d+)x(\d+)@/.exec(screen.mode || "");
    let w = match ? Number(match[1]) : 1920, h = match ? Number(match[2]) : 1080;
    if (screen.transform % 2) { const swap = w; w = h; h = swap; }
    return { width: Math.round(w / screen.scale), height: Math.round(h / screen.scale) };
}
function fromMonitor(m) {
    const candidates = (m.availableModes || []).filter(v => v.startsWith(m.width + "x" + m.height + "@") || (m.transform % 2 && v.startsWith(m.height + "x" + m.width + "@")));
    candidates.sort((a, b) => Math.abs(parseFloat(a.split("@")[1]) - m.refreshRate) - Math.abs(parseFloat(b.split("@")[1]) - m.refreshRate));
    return { output: m.name, mode: candidates[0] || m.availableModes[0] || "", scale: m.scale || 1, transform: m.transform || 0, x: m.x || 0, y: m.y || 0 };
}
function bounds(screens) {
    if (!screens.length) return { x: 0, y: 0, width: 1920, height: 1080 };
    const left = Math.min(...screens.map(s => s.x)), top = Math.min(...screens.map(s => s.y));
    return { x: left, y: top, width: Math.max(...screens.map(s => s.x + dimensions(s).width)) - left, height: Math.max(...screens.map(s => s.y + dimensions(s).height)) - top };
}
function arrange(screens, vertical) {
    let position = 0;
    return screens.map(s => { const next = Object.assign({}, s, {x: vertical ? 0 : position, y: vertical ? position : 0}); position += dimensions(s)[vertical ? "height" : "width"]; return next; });
}
function beside(screen, reference, direction) {
    const size = dimensions(screen), other = dimensions(reference);
    return { x: direction === "left" ? reference.x - size.width : direction === "right" ? reference.x + other.width : reference.x,
             y: direction === "above" ? reference.y - size.height : direction === "below" ? reference.y + other.height : reference.y };
}
