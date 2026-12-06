import QtQuick
import QtQuick.Controls as Controls
import "."

Column {
    id: root
    property var editor
    property string provider: "All"
    property string selectedId: ""
    property string previewId: ""
    onSelectedIdChanged: {
        previewId = "";
        previewDelay.restart();
    }
    onVisibleChanged: {
        previewId = "";
        if (visible) {
            WidgetCatalogue.refresh();
            previewDelay.restart();
        } else
            previewDelay.stop();
    }
    Timer {
        id: previewDelay
        interval: 250
        onTriggered: if (root.visible)
            root.previewId = root.selectedId
    }
    readonly property var selected: WidgetCatalogue.find(selectedId)
    readonly property var filtered: WidgetCatalogue.entries.filter(e => (provider === "All" || e.provider === provider) && (e.name + " " + e.provider + " " + e.category).toLowerCase().indexOf(search.text.toLowerCase()) >= 0)
    spacing: 10
    SectionLabel {
        text: "Installed Ryoku widget libraries"
    }
    Choice {
        value: root.provider
        choices: ["All", "Ryoku", "Python", "ii", "iRiS"].map(p => ({
                    label: p,
                    value: p
                }))
        onChosen: value => {
            root.provider = value;
            root.selectedId = "";
        }
    }
    Field {
        id: search
        width: parent.width
        placeholderText: "Search clocks, media, weather, system widgets…"
    }
    ListView {
        width: parent.width
        height: Math.min(280, Math.max(60, contentHeight))
        clip: true
        spacing: 4
        model: root.filtered
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        delegate: MenuRow {
            required property var modelData
            width: ListView.view.width - 14
            text: modelData.name
            subtext: modelData.provider + (modelData.category ? " · " + modelData.category : "")
            symbol: "stage"
            active: root.selectedId === modelData.id
            onClicked: root.selectedId = modelData.id
        }
    }
    SectionLabel {
        width: parent.width
        wrapMode: Text.WordWrap
        text: WidgetCatalogue.error || (WidgetCatalogue.loading ? "Reading installed libraries…" : root.filtered.length + " widgets available. Select one, then add it to your desktop.")
    }
    Loader {
        width: parent.width
        height: active ? 200 : 0
        active: root.previewId.length > 0 && root.visible && SessionActivity.active
        sourceComponent: Component {
            Item {
                RyokuWidget {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, 420)
                    height: parent.height
                    options: ({
                            ryokuId: root.previewId
                        })
                }
                // A preview is for selection, not for activating widget controls.
                MouseArea {
                    anchors.fill: parent
                }
            }
        }
    }
    ActionButton {
        text: root.selected ? "Add " + root.selected.name : "Select a Ryoku widget"
        enabled: !!root.selected && root.editor.draft.desktop_widgets.length < 24
        primary: true
        onClicked: root.editor.addDesktop("ryoku", root.selected)
    }
    SectionLabel {
        width: parent.width
        wrapMode: Text.WordWrap
        text: "Original installed widget designs. Placement and size save here. Some data widgets need Ryoku background services or account/location setup. Only selected previews and added widgets are loaded."
    }
}
