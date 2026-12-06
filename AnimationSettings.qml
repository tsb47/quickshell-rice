import QtQuick
import QtQuick.Controls as Controls
import "."

Flickable {
    id: root
    property var editor
    clip: true
    contentHeight: body.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }
    Column {
        id: body
        width: Math.min(parent.width - 14, 680)
        spacing: 18
        PageTitle {
            text: "Motion"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Shorter durations feel faster. The default is 160 ms for windows and workspaces, with quicker fades."
        }
        Row {
            spacing: 8
            ActionButton {
                text: "Instant"
                onClicked: {
                    root.editor.setValue("animations_enabled", false);
                }
            }
            ActionButton {
                text: "Snappy"
                onClicked: {
                    root.editor.setValue("animations_enabled", true);
                    root.editor.setValue("animation_duration", 160);
                    root.editor.setValue("animation_curve", "quick");
                }
            }
            ActionButton {
                text: "Smooth"
                onClicked: {
                    root.editor.setValue("animations_enabled", true);
                    root.editor.setValue("animation_duration", 280);
                    root.editor.setValue("animation_curve", "smooth");
                }
            }
        }
        SettingToggle {
            width: parent.width
            label: "Enable animations"
            value: root.editor.draft.animations_enabled
            onChanged: value => root.editor.setValue("animations_enabled", value)
        }
        SettingSlider {
            width: parent.width
            label: "Transition duration"
            from: 60
            to: 500
            step: 10
            unit: "ms"
            value: root.editor.draft.animation_duration
            onChanged: value => root.editor.setValue("animation_duration", value)
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        }
        SectionHeader {
            text: "Motion curve"
        }
        Choice {
            value: root.editor.draft.animation_curve
            choices: [
                {
                    label: "Quick settle",
                    value: "quick"
                },
                {
                    label: "Smooth ease-out",
                    value: "smooth"
                },
                {
                    label: "Linear",
                    value: "linear"
                }
            ]
            onChosen: value => root.editor.setValue("animation_curve", value)
        }
        SectionHeader {
            text: "Window transition"
        }
        Choice {
            value: root.editor.draft.window_animation
            choices: [
                {
                    label: "Subtle scale",
                    value: "popin"
                },
                {
                    label: "Slide",
                    value: "slide"
                },
                {
                    label: "Fade only",
                    value: "fade"
                }
            ]
            onChosen: value => root.editor.setValue("window_animation", value)
        }
        SectionHeader {
            text: "Workspace transition"
        }
        Choice {
            value: root.editor.draft.workspace_animation
            choices: [
                {
                    label: "Slide and fade",
                    value: "slidefade"
                },
                {
                    label: "Slide",
                    value: "slide"
                },
                {
                    label: "Fade",
                    value: "fade"
                }
            ]
            onChosen: value => root.editor.setValue("workspace_animation", value)
        }
        SectionHeader {
            text: "Wallpaper transition"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Wallpaper changes use one smooth fade. The duration is set in the wallpaper picker options."
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        }
        SectionHeader {
            text: "Individual elements"
        }
        Repeater {
            model: [
                {
                    key: "animate_windows",
                    label: "Window motion"
                },
                {
                    key: "animate_workspaces",
                    label: "Workspace motion"
                },
                {
                    key: "animate_layers",
                    label: "Panel motion"
                },
                {
                    key: "animate_fade",
                    label: "Fades and borders"
                },
                {
                    key: "animate_ui",
                    label: "Shell controls and popovers"
                }
            ]
            SettingToggle {
                required property var modelData
                width: body.width
                label: modelData.label
                value: root.editor.draft[modelData.key]
                onChanged: value => root.editor.setValue(modelData.key, value)
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        }
        SectionHeader {
            text: "Battery"
        }
        SettingToggle {
            width: parent.width
            label: "Reduce effects on battery"
            value: root.editor.draft.power_reduce_on_battery !== false
            onChanged: value => root.editor.setValue("power_reduce_on_battery", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "While on battery power, window shadows turn off and the internal display is capped at 60 Hz. Everything restores automatically on AC power."
        }
    }
}
