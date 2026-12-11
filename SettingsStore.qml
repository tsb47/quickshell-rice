pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Schema.js" as Schema

QtObject {
    id: root
    readonly property string path: Paths.config + "/rice/look.json"
    readonly property string helper: Quickshell.env("RICE_STAGE_HELPER") || Paths.helper("rice-stage")
    readonly property var defaults: Schema.clone(Schema.defaults)
    property var data: Schema.normalize({})
    property var persisted: Schema.normalize({})
    property var pending: ({})
    property var sent: ({})
    property var undoStack: []
    property var gestureBefore: ({})
    property int attempts: 0
    // A config reload tears down the scene and kills any in-flight helper, so a
    // save that answers with no output at all is treated as transient for a few
    // rounds before it is reported as a real failure.
    readonly property int maxAttempts: 4
    property string error: ""
    property bool ready: false
    property string message: error || (busy ? "Saving…" : "Saved")
    readonly property bool busy: writer.running || Object.keys(pending).length > 0
    readonly property bool dirty: busy || Object.keys(pending).length > 0
    readonly property bool hasPending: Object.keys(pending).length > 0
    readonly property bool canUndo: undoStack.length > 0 || Object.keys(gestureBefore).length > 0
    function change(key, value) {
        patch({
            [key]: value
        });
    }
    function reload() {
        if (!writer.running)
            reader.reload();
    }
    function screenFor(name) {
        return Quickshell.screens.find(s => s.name === name) || (Quickshell.screens.length ? Quickshell.screens[0] : null);
    }
    function desktopCanvas(screenName) {
        const screen = root.screenFor(screenName || "");
        const width = screen ? Number(screen.width) : 1920;
        const height = screen ? Number(screen.height) : 1080;
        const bar = data.bar_visible ? Number(data.bar_height || 0) : 0;
        const edge = Number(data.bar_margin_y || 0);
        const top = data.bar_visible && data.bar_position !== "bottom" ? bar + edge + 12 : 12;
        const bottom = data.bar_visible && data.bar_position === "bottom" ? bar + edge + 12 : 12;
        return {
            width: Math.max(320, width - 24),
            height: Math.max(240, height - top - bottom)
        };
    }
    function desktopGridSize() {
        return Math.max(16, Math.round(Number(data.desktop_grid_size || 40)));
    }
    function snapDesktop(value) {
        return data.desktop_grid ? Math.round(value / desktopGridSize()) * desktopGridSize() : value;
    }
    function desktopPlace(widget, x, y, width, height, canvas) {
        const w = Math.round(Math.max(160, Math.min(800, width)));
        const h = Math.round(Math.max(100, Math.min(600, height)));
        const maxX = Math.max(0, canvas.width - w);
        const maxY = Math.max(0, canvas.height - h);
        const px = Math.max(0, Math.min(maxX, snapDesktop(x)));
        const py = Math.max(0, Math.min(maxY, snapDesktop(y)));
        return Object.assign({}, widget, {
            x: maxX > 0 ? px / maxX : 0,
            y: maxY > 0 ? py / maxY : 0,
            width: w,
            height: h
        });
    }
    function layoutGroup(list, mode, canvas) {
        const gap = data.desktop_grid ? desktopGridSize() : 16;
        let next = list.map(w => Object.assign({}, w));
        if (mode === "grid") {
            const n = next.length;
            const cols = Math.max(1, Math.min(n, Math.ceil(Math.sqrt(n))));
            const rows = Math.max(1, Math.ceil(n / cols));
            const cellW = Math.max(120, (canvas.width - gap * (cols - 1)) / cols);
            const cellH = Math.max(80, (canvas.height - gap * (rows - 1)) / rows);
            next = next.map((w, i) => {
                const c = i % cols, r = Math.floor(i / cols);
                const width = Math.max(160, Math.min(800, cellW));
                const height = Math.max(100, Math.min(600, cellH));
                return desktopPlace(w, c * (cellW + gap) + (cellW - width) / 2, r * (cellH + gap) + (cellH - height) / 2, width, height, canvas);
            });
        } else if (mode === "row") {
            const total = next.reduce((sum, w) => sum + w.width, 0);
            const available = Math.max(1, canvas.width - gap * (next.length - 1));
            const scale = Math.min(1, available / Math.max(1, total));
            const widths = next.map(w => Math.max(160, Math.round(w.width * scale)));
            let x = Math.max(0, (canvas.width - widths.reduce((a, b) => a + b, 0) - gap * (next.length - 1)) / 2);
            const maxH = Math.max(...next.map(w => Math.max(100, Math.round(w.height * scale))));
            next = next.map((w, i) => {
                const height = Math.max(100, Math.round(w.height * scale));
                const placed = desktopPlace(w, x, (canvas.height - maxH) / 2 + (maxH - height) / 2, widths[i], height, canvas);
                x += widths[i] + gap;
                return placed;
            });
        } else if (mode === "column") {
            const total = next.reduce((sum, w) => sum + w.height, 0);
            const available = Math.max(1, canvas.height - gap * (next.length - 1));
            const scale = Math.min(1, available / Math.max(1, total));
            const heights = next.map(w => Math.max(100, Math.round(w.height * scale)));
            let y = Math.max(0, (canvas.height - heights.reduce((a, b) => a + b, 0) - gap * (next.length - 1)) / 2);
            const maxW = Math.max(...next.map(w => Math.max(160, Math.round(w.width * scale))));
            next = next.map((w, i) => {
                const width = Math.max(160, Math.round(w.width * scale));
                const placed = desktopPlace(w, (canvas.width - maxW) / 2 + (maxW - width) / 2, y, width, heights[i], canvas);
                y += heights[i] + gap;
                return placed;
            });
        } else {
            let x = 0, y = 0, rowHeight = 0;
            next = next.map(w => {
                const width = Math.max(160, Math.min(800, Math.round(w.width)));
                const height = Math.max(100, Math.min(600, Math.round(w.height)));
                if (x > 0 && x + width > canvas.width) {
                    x = 0;
                    y += rowHeight + gap;
                    rowHeight = 0;
                }
                const placed = desktopPlace(w, x, y, width, height, canvas);
                x += width + gap;
                rowHeight = Math.max(rowHeight, height);
                return placed;
            });
        }
        return next;
    }
    function autoLayout(mode) {
        const list = Array.isArray(data.desktop_widgets) ? data.desktop_widgets : [];
        if (!list.length)
            return;
        const groups = ({});
        list.forEach(w => {
            const key = w.monitor === "*" ? "" : (w.monitor || "");
            if (!groups[key])
                groups[key] = [];
            groups[key].push(w);
        });
        const placed = ({});
        Object.keys(groups).forEach(key => {
            layoutGroup(groups[key], mode, desktopCanvas(key)).forEach(w => {
                placed[w.id] = w;
            });
        });
        change("desktop_widgets", list.map(w => placed[w.id] || w));
    }
    function alignWidgets(mode) {
        const next = (Array.isArray(data.desktop_widgets) ? data.desktop_widgets : []).map(w => {
            const canvas = desktopCanvas(w.monitor === "*" ? "" : (w.monitor || ""));
            const width = Math.min(800, Math.max(160, Math.round(w.width)));
            const height = Math.min(600, Math.max(100, Math.round(w.height)));
            let x = w.x * Math.max(0, canvas.width - width);
            let y = w.y * Math.max(0, canvas.height - height);
            if (mode === "left")
                x = 0;
            else if (mode === "centre")
                x = (canvas.width - width) / 2;
            else if (mode === "right")
                x = canvas.width - width;
            else if (mode === "top")
                y = 0;
            else if (mode === "middle")
                y = (canvas.height - height) / 2;
            else if (mode === "bottom")
                y = canvas.height - height;
            return desktopPlace(w, x, y, width, height, canvas);
        });
        change("desktop_widgets", next);
    }
    function fitWidgets() {
        WidgetCatalogue.refresh();
        const next = (Array.isArray(data.desktop_widgets) ? data.desktop_widgets : []).map(w => {
            const canvas = desktopCanvas(w.monitor === "*" ? "" : (w.monitor || ""));
            let width = w.width, height = w.height;
            if (w.type === "ryoku" && w.settings && w.settings.ryokuId) {
                const entry = WidgetCatalogue.find(w.settings.ryokuId);
                if (entry) {
                    width = Number(entry.width) || width;
                    height = Number(entry.height) || height;
                }
            } else if (w.type === "calendar") {
                width = 300;
                height = 300;
            }
            return desktopPlace(w, w.x * Math.max(0, canvas.width - Math.min(800, Math.max(160, width))), w.y * Math.max(0, canvas.height - Math.min(600, Math.max(100, height))), width, height, canvas);
        });
        change("desktop_widgets", next);
    }
    function setWidgetAutoStyle(enabled) {
        const next = (Array.isArray(data.desktop_widgets) ? data.desktop_widgets : []).map(w => Object.assign({}, w, {
                settings: Object.assign({}, w.settings || {}, {
                    autoStyle: enabled === true
                })
            }));
        change("desktop_widgets", next);
    }
    function patch(values) {
        const next = Object.assign({}, pending), before = Object.assign({}, gestureBefore);
        let changed = false;
        Object.keys(values).forEach(k => {
            if (JSON.stringify(data[k]) === JSON.stringify(values[k]))
                return;
            if (!(k in before))
                before[k] = Schema.clone(data[k]);
            next[k] = values[k];
            changed = true;
        });
        if (!changed)
            return;
        gestureBefore = before;
        pending = next;
        // Shallow merge only: normalise() deep-clones the whole defaults object,
        // which made every slider pixel cost ~170 us and invalidated every
        // settings.data binding in the shell. rice-stage validates on apply.
        data = Object.assign({}, data, values);
        attempts = 0;
        error = "";
        debounce.restart();
        gesture.restart();
    }
    function discard() {
        // Live-apply keeps the last persisted file as the rollback point.
        debounce.stop();
        gesture.stop();
        pending = ({});
        gestureBefore = ({});
        error = "";
        data = Schema.normalize(Schema.clone(persisted));
    }
    function finishGesture() {
        if (Object.keys(gestureBefore).length) {
            undoStack = undoStack.concat([gestureBefore]).slice(-40);
            gestureBefore = ({});
        }
    }
    function undo() {
        finishGesture();
        if (!undoStack.length)
            return;
        const last = undoStack[undoStack.length - 1];
        undoStack = undoStack.slice(0, -1);
        pending = Object.assign({}, pending, last);
        data = Object.assign({}, data, last);
        debounce.restart();
    }
    function flush() {
        if (writer.running || !Object.keys(pending).length)
            return;
        sent = pending;
        pending = ({});
        writer.result = null;
        writer.command = ["/usr/bin/python3", helper, "apply", JSON.stringify(sent)];
        writer.running = true;
    }
    function retry() {
        pending = Object.assign({}, sent, pending);
        error = "";
        flush();
    }
    property Timer debounce: Timer {
        interval: 180
        onTriggered: root.flush()
    }
    property Timer gesture: Timer {
        interval: 700
        onTriggered: root.finishGesture()
    }
    property Timer retryTimer: Timer {
        interval: 400 * Math.max(1, root.attempts)
        onTriggered: root.flush()
    }
    property Process writer: Process {
        property var result: null
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.writer.result = JSON.parse(text);
                } catch (e) {}
            }
        }
        onExited: (code, status) => {
            const value = result;
            if (value && value.settings) {
                root.persisted = Schema.normalize(value.settings);
                root.data = Object.assign({}, root.persisted, root.pending);
            }
            if (code !== 0 || !value || !value.ok) {
                // No parsed reply at all means the helper died before printing.
                // Usually a config reload destroyed the scene mid-apply, so keep
                // the optimistic value and try again instead of blaming the save.
                if (!value && root.attempts < root.maxAttempts) {
                    root.attempts += 1;
                    root.pending = Object.assign({}, root.sent, root.pending);
                    root.retryTimer.restart();
                    return;
                }
                root.attempts = 0;
                root.error = value ? value.message : "Could not save changes. Retry.";
                if (Quickshell.env("RICE_STAGE_PREVIEW") !== "1")
                    Quickshell.execDetached(["notify-send", "-a", "Rice settings", "Could not save settings", root.error]);
                if (!value || !value.saved)
                    root.data = Schema.normalize(Object.assign({}, root.persisted, root.pending));
            } else {
                root.attempts = 0;
                root.error = "";
            }
            if (Object.keys(root.pending).length)
                root.debounce.restart();
        }
    }
    property FileView reader: FileView {
        path: root.path
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.persisted = Schema.normalize(JSON.parse(text()));
                if (!root.writer.running)
                    root.data = Schema.normalize(Object.assign({}, root.persisted, root.pending));
                root.ready = true;
            } catch (e) {
                root.error = "Could not read saved appearance settings.";
                root.ready = true;
            }
        }
        onLoadFailed: {
            root.error = "Could not read appearance settings; showing defaults.";
            root.ready = true;
        }
    }
}
