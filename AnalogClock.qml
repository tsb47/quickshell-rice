import QtQuick
import "."

Item {
    id: root
    property date now: new Date()
    property bool seconds: false
    property color foreground: Theme.text
    property color accentColor: Theme.accent
    property color borderColor: Theme.border
    property color subtextColor: Theme.subtext
    onNowChanged: if (visible)
        canvas.requestPaint()
    onVisibleChanged: if (visible)
        canvas.requestPaint()
    onForegroundChanged: canvas.requestPaint()
    onAccentColorChanged: canvas.requestPaint()
    onBorderColorChanged: canvas.requestPaint()
    onSubtextColorChanged: canvas.requestPaint()
    Connections {
        target: Theme
        function onAccentChanged() {
            canvas.requestPaint();
        }
        function onTextChanged() {
            canvas.requestPaint();
        }
        function onBorderChanged() {
            canvas.requestPaint();
        }
    }
    Canvas {
        id: canvas
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const radius = Math.min(width, height) / 2 - 2;
            if (radius <= 0)
                return;
            ctx.translate(width / 2, height / 2);
            ctx.lineCap = "round";
            ctx.strokeStyle = root.borderColor;
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.arc(0, 0, radius, 0, Math.PI * 2);
            ctx.stroke();
            ctx.strokeStyle = root.subtextColor;
            ctx.lineWidth = Math.max(1, radius / 20);
            for (let i = 0; i < 12; i++) {
                const a = i * Math.PI / 6;
                ctx.beginPath();
                ctx.moveTo(Math.sin(a) * radius * .81, -Math.cos(a) * radius * .81);
                ctx.lineTo(Math.sin(a) * radius * .9, -Math.cos(a) * radius * .9);
                ctx.stroke();
            }
            function hand(angle, length, color, line) {
                ctx.strokeStyle = color;
                ctx.lineWidth = line;
                ctx.beginPath();
                ctx.moveTo(0, 0);
                ctx.lineTo(Math.sin(angle) * length, -Math.cos(angle) * length);
                ctx.stroke();
            }
            hand((root.now.getHours() % 12 + root.now.getMinutes() / 60) * Math.PI / 6, radius * .49, root.foreground, Math.max(2, radius / 15));
            hand(root.now.getMinutes() * Math.PI / 30, radius * .72, root.accentColor, Math.max(1.5, radius / 24));
            if (root.seconds)
                hand(root.now.getSeconds() * Math.PI / 30, radius * .76, Theme.red, 1);
            ctx.fillStyle = root.accentColor;
            ctx.beginPath();
            ctx.arc(0, 0, Math.max(2, radius / 20), 0, Math.PI * 2);
            ctx.fill();
        }
    }
}
