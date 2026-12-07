import QtQuick
import "."

Item {
    id: root
    property var bar
    property string zone
    property var hiddenIds: []
    property real naturalWidth: 0
    property bool measureQueued: false
    readonly property bool islandGroups: bar.settings.data.bar_style === "islands" && bar.settings.data.bar_island_mode === "groups"
    readonly property real edgePad: islandGroups ? bar.inset + 8 : (bar.islandStyle ? 0 : bar.inset)
    readonly property bool drawerZone: zone === "right"
    readonly property bool drawerExpanded: drawerZone && bar.drawerOpen
    readonly property real clockCenter: {
        const item = itemFor("clock");
        if (!item || !item.visible)
            return width / 2;
        const point = item.mapToItem(row, item.width / 2, 0);
        return row.x + point.x;
    }
    function isDrawerType(type) {
        return drawerZone && type !== "power";
    }
    function itemFor(type) {
        for (let i = 0; i < widgets.count; i++) {
            let item = widgets.itemAt(i);
            if (item && item.modelData === type && item.widget)
                return item.widget;
        }
        return null;
    }
    function scheduleMeasure() {
        if (measureQueued)
            return;
        measureQueued = true;
        Qt.callLater(function () {
            measureQueued = false;
            root.measure();
        });
    }
    function sameHidden(a, b) {
        if (a.length !== b.length)
            return false;
        for (let i = 0; i < a.length; i++)
            if (a[i] !== b[i])
                return false;
        return true;
    }
    function measure() {
        let items = [], total = root.edgePad * 2;
        for (let i = 0; i < widgets.count; i++) {
            const w = widgets.itemAt(i);
            if (w && w.availableItem) {
                items.push(w);
                total += w.widget.width + bar.effectiveSpacing;
            }
        }
        let hidden = [];
        items.filter(w => w.widget.options.visibility === "overflow").forEach(w => {
            hidden.push(w.modelData);
            total -= w.widget.width + bar.effectiveSpacing;
        });
        naturalWidth = total + (hidden.length ? 32 : 0);
        let ordered = items.filter(w => hidden.indexOf(w.modelData) < 0 && !root.isDrawerType(w.modelData)).sort((a, b) => (a.widget.options.priority + (a.widget.options.visibility === "keep" ? 1000 : 0)) - (b.widget.options.priority + (b.widget.options.visibility === "keep" ? 1000 : 0)));
        while (total + (hidden.length ? 32 : 0) > width && ordered.length > 1) {
            let w = ordered.shift();
            hidden.push(w.modelData);
            total -= w.widget.width + bar.effectiveSpacing;
        }
        if (!sameHidden(hiddenIds, hidden))
            hiddenIds = hidden;
    }
    onWidthChanged: scheduleMeasure()
    Connections {
        target: root.bar.settings
        function onDataChanged() {
            root.scheduleMeasure();
        }
    }
    Rectangle {
        visible: root.islandGroups && widgets.count > 0
        width: Math.min(parent.width, row.implicitWidth + root.edgePad * 2)
        height: parent.height
        x: root.zone === "right" ? parent.width - width : root.zone === "center" ? (parent.width - width) / 2 : 0
        radius: root.bar.effectiveRadius
        color: root.bar.surfaceFill
        border.width: root.bar.settings.data.bar_border
        border.color: root.bar.itemBorder
    }
    Row {
        id: row
        x: root.zone === "right" ? Math.max(root.edgePad, root.width - implicitWidth - root.edgePad) : root.zone === "center" ? Math.max(0, (root.width - implicitWidth) / 2) : root.edgePad
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.bar.effectiveSpacing
        Repeater {
            id: widgets
            model: root.bar.layout[root.zone]
            onItemAdded: root.scheduleMeasure()
            onItemRemoved: root.scheduleMeasure()
            Item {
                id: host
                required property string modelData
                readonly property bool isDrawer: root.isDrawerType(modelData)
                readonly property var widget: inner
                readonly property bool availableItem: !!inner && inner.relevant && root.hiddenIds.indexOf(modelData) < 0
                width: isDrawer ? (root.drawerExpanded ? inner.width : 0) : (inner ? inner.width : 0)
                height: root.bar.islandStyle ? root.bar.height : root.bar.height - 6
                clip: isDrawer
                visible: availableItem
                opacity: isDrawer && !root.drawerExpanded ? 0 : 1
                Behavior on width {
                    enabled: host.isDrawer
                    NumberAnimation {
                        duration: Motion.duration(root.drawerExpanded ? 190 : 150)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on opacity {
                    enabled: host.isDrawer
                    NumberAnimation {
                        duration: Motion.duration(root.drawerExpanded ? 150 : 100)
                        easing.type: Easing.OutCubic
                    }
                }
                BarWidget {
                    id: inner
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: host.isDrawer ? parent.right : undefined
                    widgetType: host.modelData
                    bar: root.bar
                    visible: !!inner && inner.relevant && root.hiddenIds.indexOf(host.modelData) < 0
                    onWidthChanged: root.scheduleMeasure()
                    onOptionsChanged: root.scheduleMeasure()
                    onRelevantChanged: root.scheduleMeasure()
                }
            }
        }
        BarButton {
            id: overflow
            visible: root.hiddenIds.length > 0
            symbol: "more"
            quiet: true
            hoverStyle: Theme.barHoverStyle
            foreground: root.bar.itemText
            accent: root.bar.itemAccent
            tooltip: "More controls"
            tooltipBlocked: root.bar.ui.active.length > 0
            implicitHeight: root.bar.islandStyle ? root.bar.height : root.bar.height - 6
            onClicked: {
                root.bar.popupAnchor = overflow;
                root.bar.ui.open("overflow", root.bar.screenName, true);
            }
        }
    }
}
