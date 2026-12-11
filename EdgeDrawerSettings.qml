import QtQuick
import QtQuick.Controls as Controls
import "."

// Drawer settings page. Loaded by Stage, and linked from the left drawer and
// the settings search index.
Flickable {
    id: root

    property var editor
    property var settings: editor ? editor.settings : null
    property var draft: editor ? editor.draft : (settings ? settings.data : ({}))

    clip: true
    contentHeight: body.implicitHeight + 24
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }

    function setValue(key, value) {
        if (editor)
            editor.setValue(key, value);
        else if (settings)
            settings.change(key, value);
    }
    function reset() {
        if (!settings)
            return;
        const keys = ["edge_drawers", "edge_drawer_settings", "edge_drawer_media", "edge_drawer_power", "edge_drawer_delay", "edge_drawer_motion", "edge_drawer_handles", "edge_drawer_width", "edge_drawer_media_height", "glass_blur"];
        const patch = {};
        keys.forEach(key => patch[key] = settings ? settings.defaults[key] : undefined);
        if (editor && editor.settings)
            editor.settings.patch(patch);
    }

    Column {
        id: body
        width: Math.min(parent.width - 12, 660)
        spacing: 10

        Row {
            width: parent.width
            Text {
                text: "Edge drawers"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.typeTitle
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
            Item {
                width: Math.max(0, parent.width - 260)
                height: 1
            }
            ActionButton {
                text: "Reset"
                symbol: "restart"
                anchors.verticalCenter: parent.verticalCenter
                onClicked: root.reset()
            }
        }

        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Hover the outer few pixels of the left, right, or bottom edge. A tab pops out, then the glass sheet slides in. Click the tab or the edge strip to open immediately."
        }

        SectionHeader {
            text: "General"
        }
        SettingToggle {
            width: parent.width
            label: "Enable edge drawers"
            value: root.draft.edge_drawers !== false
            onChanged: value => root.setValue("edge_drawers", value)
        }
        SettingToggle {
            width: parent.width
            label: "Show pop-out handles"
            value: root.draft.edge_drawer_handles !== false
            onChanged: value => root.setValue("edge_drawer_handles", value)
        }
        SettingToggle {
            width: parent.width
            label: "Frosted glass blur"
            value: root.draft.glass_blur !== false
            onChanged: value => root.setValue("glass_blur", value)
        }

        SectionHeader {
            text: "Feel"
        }
        SettingSlider {
            width: parent.width
            label: "Open after hover"
            value: root.draft.edge_drawer_delay === undefined ? 220 : root.draft.edge_drawer_delay
            from: 80
            to: 600
            step: 10
            unit: "ms"
            onChanged: value => root.setValue("edge_drawer_delay", Math.round(value))
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "A shorter delay makes the edge feel more eager; a longer one gives the tab time to settle before the sheet moves."
        }

        SettingSlider {
            width: parent.width
            label: "Motion duration"
            value: root.draft.edge_drawer_motion === undefined ? 1.0 : root.draft.edge_drawer_motion
            from: 0.6
            to: 1.5
            step: 0.01
            percent: true
            onChanged: value => root.setValue("edge_drawer_motion", Math.round(value * 100) / 100)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "100% is the tuned default. Lower values are snappier; higher values let the sheet settle more slowly. The global animation switch still applies."
        }

        SectionHeader {
            text: "Size"
        }
        SettingSlider {
            width: parent.width
            label: "Side drawer width"
            value: root.draft.edge_drawer_width === undefined ? 356 : root.draft.edge_drawer_width
            from: 320
            to: 480
            step: 4
            unit: "px"
            onChanged: value => root.setValue("edge_drawer_width", Math.round(value))
        }
        SettingSlider {
            width: parent.width
            label: "Now playing height"
            value: root.draft.edge_drawer_media_height === undefined ? 272 : root.draft.edge_drawer_media_height
            from: 260
            to: 360
            step: 4
            unit: "px"
            onChanged: value => root.setValue("edge_drawer_media_height", Math.round(value))
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "The now playing sheet grows upward from the bottom edge. Taller layouts give the artwork and player switcher more room; shorter ones stay out of the way."
        }

        SectionHeader {
            text: "Edges"
        }
        SettingToggle {
            width: parent.width
            label: "Left · quick settings"
            value: root.draft.edge_drawer_settings !== false
            onChanged: value => root.setValue("edge_drawer_settings", value)
        }
        SettingToggle {
            width: parent.width
            label: "Bottom · now playing"
            value: root.draft.edge_drawer_media !== false
            onChanged: value => root.setValue("edge_drawer_media", value)
        }
        SettingToggle {
            width: parent.width
            label: "Right · power & session"
            value: root.draft.edge_drawer_power !== false
            onChanged: value => root.setValue("edge_drawer_power", value)
        }

        Divider {}

        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Tip: the same controls are available from the left drawer’s Design grid and by searching “edge drawers” in Stage."
        }
    }
}
