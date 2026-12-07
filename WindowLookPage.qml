import QtQuick
import QtQuick.Controls as Controls
import "."

Flickable {
    id: root
    property var editor
    readonly property var draft: editor.draft
    anchors.fill: parent
    clip: true
    contentHeight: lookColumn.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }
    Column {
        id: lookColumn
        width: Math.min(parent.width - 12, 660)
        spacing: 18
        SettingSlider {
            width: parent.width
            label: "Corner rounding"
            from: 0
            to: 32
            step: 1
            unit: "px"
            value: root.draft.rounding
            onChanged: value => root.editor.setValue("rounding", Math.round(value))
        }
        SettingToggle {
            width: parent.width
            label: "Match bar, drawers, menus and settings to window rounding"
            value: root.draft.link_rounding !== false
            onChanged: value => root.editor.setValue("link_rounding", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.draft.link_rounding !== false ? "One corner radius for windows, the bar, drawers, bar menus and Stage settings." : "Windows keep their own radius. Interface surfaces use the radius below."
        }
        SettingSlider {
            visible: root.draft.link_rounding === false
            width: parent.width
            label: "Interface corner rounding"
            from: 0
            to: 32
            step: 1
            unit: "px"
            value: root.draft.ui_radius
            onChanged: value => root.editor.setValue("ui_radius", Math.round(value))
        }
        Repeater {
            model: [
                {
                    label: "Inner gaps",
                    key: "gaps_in",
                    from: 0,
                    to: 80,
                    step: 1,
                    unit: "px"
                },
                {
                    label: "Outer gaps",
                    key: "gaps_out",
                    from: 0,
                    to: 120,
                    step: 1,
                    unit: "px"
                },
                {
                    label: "Border width",
                    key: "border_size",
                    from: 0,
                    to: 12,
                    step: 1,
                    unit: "px"
                },
                {
                    label: "Active window opacity",
                    key: "opacity",
                    from: 0.55,
                    to: 1,
                    step: 0.01,
                    unit: "%"
                },
                {
                    label: "Inactive window opacity",
                    key: "inactive_opacity",
                    from: 0.55,
                    to: 1,
                    step: 0.01,
                    unit: "%"
                },
                {
                    label: "Panel glass opacity",
                    key: "panel_opacity",
                    from: 0.35,
                    to: 0.95,
                    step: 0.01,
                    unit: "%"
                }
            ]
            SettingSlider {
                required property var modelData
                width: lookColumn.width
                label: modelData.label
                from: modelData.from
                to: modelData.to
                step: modelData.step
                unit: modelData.unit
                percent: modelData.unit === "%"
                value: root.draft[modelData.key]
                onChanged: value => root.editor.setValue(modelData.key, modelData.unit === "%" ? Math.round(value * 100) / 100 : Math.round(value))
            }
        }
        SettingToggle {
            width: parent.width
            label: "Background blur"
            value: root.draft.blur
            onChanged: value => root.editor.setValue("blur", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Off keeps rendering light on the GPU."
        }
        SettingToggle {
            width: parent.width
            label: "Edge drawers"
            value: root.draft.edge_drawers !== false
            onChanged: value => root.editor.setValue("edge_drawers", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Hover the left, bottom or right screen edge for quick settings, now playing and power."
        }
        SettingToggle {
            width: parent.width
            label: "Frosted glass blur"
            value: root.draft.glass_blur !== false
            onChanged: value => root.editor.setValue("glass_blur", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Blurs the wallpaper and windows behind the bar, popovers and drawers. Turn off on battery if the compositor feels heavy."
        }
        SettingToggle {
            width: parent.width
            label: "Window shadows"
            value: root.draft.shadows
            onChanged: value => root.editor.setValue("shadows", value)
        }
        SettingSlider {
            width: parent.width
            label: "Blur radius"
            from: 1
            to: 10
            value: root.draft.blur_size
            onChanged: value => root.editor.setValue("blur_size", value)
        }
        SettingSlider {
            width: parent.width
            label: "Blur passes"
            from: 1
            to: 4
            value: root.draft.blur_passes
            onChanged: value => root.editor.setValue("blur_passes", value)
        }
        ActionButton {
            text: "Reset window appearance"
            tooltip: "Keep the bar layout, wallpaper and system settings"
            onClicked: root.editor.resetSection()
        }
    }
}
