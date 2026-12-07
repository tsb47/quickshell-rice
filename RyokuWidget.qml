import QtQuick
import Quickshell
import "."

Item {
    id: root
    property var options: ({})
    property var extraProperties: ({})
    property bool awake: true
    readonly property var entry: WidgetCatalogue.find(options.ryokuId || "")
    property var component: null
    property var face: null
    property string error: ""
    readonly property var naturalSize: measure()
    readonly property real naturalWidth: naturalSize.width
    readonly property real naturalHeight: naturalSize.height

    function metric(key, fallback) {
        const value = face && face[key] !== undefined ? Number(face[key]) : NaN;
        return Number.isFinite(value) ? value : fallback;
    }
    function measure() {
        if (!entry || entry.sizing !== "python")
            return {
                width: Math.max(1, metric("implicitWidth", 0) || (entry ? entry.width : 300)),
                height: Math.max(1, metric("implicitHeight", 0) || (entry ? entry.height : 240))
            };
        const minW = Math.max(1, metric("minWidth", 1)), minH = Math.max(1, metric("minHeight", 1));
        const maxW = Math.max(minW, metric("maxWidth", 99999)), maxH = Math.max(minH, metric("maxHeight", 99999));
        const minAspect = Math.max(0, metric("minAspect", 0)), maxAspect = Math.max(minAspect, metric("maxAspect", 99999));
        let w = Math.max(minW, Math.min(maxW, entry.naturalWidth));
        let h = Math.max(minH, Math.min(maxH, entry.naturalHeight));
        if (minAspect > 0 && w / h < minAspect) {
            if (h * minAspect <= maxW)
                w = h * minAspect;
            else
                h = Math.max(minH, w / minAspect);
        }
        if (maxAspect > 0 && w / h > maxAspect) {
            if (w / maxAspect >= minH)
                h = w / maxAspect;
            else
                w = Math.max(minW, h * maxAspect);
        }
        return {
            width: w,
            height: h
        };
    }

    function load() {
        if (face) {
            face.destroy();
            face = null;
        }
        if (component) {
            component.destroy();
            component = null;
        }
        error = "";
        if (!entry || (!awake && entry.suspendable === true))
            return;
        component = Qt.createComponent(entry.source, Component.Asynchronous);
        create();
    }
    function create() {
        if (!component || face)
            return;
        if (component.status === Component.Error) {
            error = component.errorString();
            console.warn("Ryoku widget", options.ryokuId, error);
            return;
        }
        if (component.status !== Component.Ready)
            return;
        const properties = Object.assign({}, entry.properties || {}, root.extraProperties || {});
        face = component.createObject(canvas, properties);
        if (!face) {
            error = component.errorString();
            return;
        }
        if (entry.provider !== "Python" || entry.sizing === "python") {
            face.width = Qt.binding(() => root.naturalWidth);
            face.height = Qt.binding(() => root.naturalHeight);
        }
        attachPython();
    }
    function attachPython() {
        if (entry && entry.provider === "Python" && entry.sizing !== "python" && face && face.item) {
            face.item.parent = canvas;
            face.item.visible = true;
        }
    }
    onEntryChanged: load()
    onExtraPropertiesChanged: load()
    // Keep editors, calendars and timers alive so sleep does not discard input.
    onAwakeChanged: if (entry && entry.suspendable === true)
        load()
    Component.onCompleted: {
        WidgetCatalogue.refresh();
        if (!component)
            load();
    }
    Component.onDestruction: {
        if (face)
            face.destroy();
        if (component)
            component.destroy();
    }
    Connections {
        target: root.component
        function onStatusChanged() {
            root.create();
        }
    }
    Connections {
        target: root.entry && root.entry.provider === "Python" && root.entry.sizing !== "python" ? root.face : null
        ignoreUnknownSignals: true
        function onItemChanged() {
            root.attachPython();
        }
    }
    Item {
        id: canvas
        width: root.naturalWidth
        height: root.naturalHeight
        anchors.centerIn: parent
        scale: Math.min(root.width / width, root.height / height)
    }
    Text {
        anchors.fill: parent
        anchors.margins: 8
        visible: !root.face || root.error.length > 0
        text: root.error ? "Widget could not load\n" + root.error : !root.entry ? "Widget is unavailable in the installed Ryoku catalogue." : "Loading widget…"
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: Theme.typeCompact
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        maximumLineCount: 6
    }
}
