import QtQuick
import Quickshell
import Quickshell.Io
import "."

// A small raw Cava bridge for the now-playing sheet. Cava writes one frame per
// line as semicolon-separated 0..100 bars; the values are smoothed here so the
// drawing stays calm between frames.
Item {
    id: root

    property bool active: false
    property int bars: 28
    property int gap: 2
    property var levels: []
    property bool want: false
    property int failures: 0
    readonly property real barWidth: Math.max(1, (width - (bars - 1) * gap) / bars)

    clip: true
    onActiveChanged: {
        want = active;
        if (!active) {
            levels = [];
            failures = 0;
            retry.stop();
        }
    }
    Component.onCompleted: want = active

    function consume(line) {
        const parts = String(line).split(";");
        const values = [];
        for (let i = 0; i < parts.length && values.length < root.bars; i++) {
            const token = parts[i].trim();
            if (token.length === 0)
                continue;
            const value = Number(token);
            if (!isFinite(value))
                continue;
            values.push(Math.pow(Math.max(0, Math.min(1, value / 100)), 0.8));
        }
        if (values.length < root.bars)
            return;
        // Frames prove the pipe is healthy; reset the backoff.
        root.failures = 0;
        retry.stop();
        const smoothed = [];
        for (let i = 0; i < root.bars; i++)
            smoothed.push((root.levels[i] || 0) * 0.45 + values[i] * 0.55);
        root.levels = smoothed;
    }

    Process {
        id: cava
        running: root.want
        command: ["/usr/bin/cava", "-p", Paths.shell + "/cava.conf"]
        stdout: SplitParser {
            onRead: line => root.consume(line)
        }
        onExited: {
            root.levels = [];
            if (!root.active)
                return;
            // Cava can exit when the audio server restarts; try again with a
            // bounded backoff instead of leaving the visualiser blank.
            root.failures = Math.min(6, root.failures + 1);
            retry.interval = Math.min(30000, 1500 * Math.pow(2, root.failures - 1));
            retry.restart();
        }
    }

    Timer {
        id: retry
        interval: 1500
        onTriggered: {
            root.want = false;
            Qt.callLater(() => {
                root.want = root.active;
            });
        }
    }

    Repeater {
        model: root.bars
        Item {
            required property int index
            x: index * (root.barWidth + root.gap)
            y: 0
            width: root.barWidth
            height: root.height

            Rectangle {
                anchors.fill: parent
                radius: 1
                color: Theme.ink(0.10)
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: Math.max(1, parent.height * Math.min(1, Math.max(0, root.levels[index] || 0)))
                radius: 1
                color: Theme.mix(Theme.accent, Theme.highlight, root.bars > 1 ? index / (root.bars - 1) : 0)
            }
        }
    }
}
