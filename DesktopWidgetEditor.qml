import QtQuick
import Quickshell
import Quickshell.Wayland
import "Schema.js" as Schema
import "."

PanelWindow {
    id: root
    property var settings
    property var ui
    property var stats
    readonly property string widgetId: ui.desktopWidgetEditing
    readonly property var widget: settings.data.desktop_widgets.find(w => w.id === root.widgetId) || null
    readonly property string title: root.widget ? (root.widget.type === "ryoku" ? (WidgetCatalogue.find(root.widget.settings.ryokuId) || {
                name: root.widget.settings.ryokuId
            }).name : (Schema.names[root.widget.type] || root.widget.type)) : ""
    visible: !!root.widget
    screen: Quickshell.screens.find(s => s.name === root.ui.desktopWidgetEditScreen) || Quickshell.screens[0] || null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-desktop-widget-editor"
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function close() {
        root.ui.closeDesktopWidget();
    }
    function moreInStage() {
        const id = root.widgetId;
        if (!id)
            return;
        root.close();
        root.ui.editWidget(id, false);
    }

    QtObject {
        id: adapter
        property var settings: root.settings
        property string selectedWidget: root.widgetId
        readonly property var draft: root.settings.data
        function setValue(key, value) {
            root.settings.change(key, value);
        }
        function updateDesktop(id, patch) {
            const list = root.settings.data.desktop_widgets.map(w => w.id === id ? Object.assign({}, w, patch) : w);
            root.settings.change("desktop_widgets", list);
        }
        function desktopValue(key, value) {
            updateDesktop(root.widgetId, {
                [key]: value
            });
        }
        function desktopOption(key, value) {
            const item = root.settings.data.desktop_widgets.find(w => w.id === root.widgetId);
            if (item)
                updateDesktop(root.widgetId, {
                    settings: Object.assign({}, item.settings, {
                        [key]: value
                    })
                });
        }
        function removeDesktop(id) {
            root.settings.change("desktop_widgets", root.settings.data.desktop_widgets.filter(w => w.id !== id));
            root.close();
        }
        function addDesktop() {
        }
    }

    FocusScope {
        anchors.fill: parent
        focus: root.visible
        Keys.onEscapePressed: root.close()
        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }
        Card {
            id: card
            anchors.centerIn: parent
            width: Math.min(520, parent.width - 40)
            height: Math.min(620, parent.height - 60)
            MouseArea {
                anchors.fill: parent
                onPressed: event => event.accepted = true
            }
            Item {
                id: header
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 18
                height: 48
                DialogHeader {
                    anchors.fill: parent
                    symbol: root.widget ? (root.widget.type === "ryoku" ? "settings" : root.widget.type) : "note"
                    title: root.title
                    meta: "Desktop widget"
                }
            }
            DesktopSettings {
                id: pane
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: header.bottom
                anchors.bottom: footer.top
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 14
                anchors.bottomMargin: 14
                compact: true
                editor: adapter
            }
            Item {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.bottomMargin: 18
                height: 34
                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    ActionButton {
                        text: "Undo"
                        enabled: root.settings.canUndo
                        onClicked: root.settings.undo()
                    }
                    ActionButton {
                        text: "More in Stage"
                        onClicked: root.moreInStage()
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    ActionButton {
                        text: "Remove"
                        danger: true
                        onClicked: adapter.removeDesktop(root.widgetId)
                    }
                    ActionButton {
                        text: "Done"
                        primary: true
                        onClicked: root.close()
                    }
                }
            }
        }
    }
}
