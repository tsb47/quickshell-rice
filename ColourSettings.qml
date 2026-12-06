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
            text: "Wallpaper colours"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "A shared palette is distilled locally from the wallpaper and distributed to the desktop and supported applications. Light wallpapers switch the desktop to a light palette automatically."
        }
        SettingToggle {
            width: parent.width
            label: "Automatically follow the wallpaper"
            value: root.editor.draft.theme_auto
            onChanged: value => root.editor.setValue("theme_auto", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Turn this off to keep the current palette when changing wallpaper."
        }
        SectionHeader {
            text: "Light or dark"
        }
        Choice {
            width: Math.min(340, parent.width)
            value: root.editor.draft.theme_mode || "auto"
            choices: [
                {
                    label: "Auto · follow the wallpaper",
                    value: "auto"
                },
                {
                    label: "Always dark",
                    value: "dark"
                },
                {
                    label: "Always light",
                    value: "light"
                }
            ]
            onChosen: value => root.editor.setValue("theme_mode", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Auto measures the wallpaper and picks light mode for bright images, dark mode otherwise."
        }
        SectionHeader {
            text: "Palette"
        }
        Choice {
            value: root.editor.draft.theme_variant
            choices: [
                {
                    label: "Balanced tonal",
                    value: "tonal"
                },
                {
                    label: "Vibrant",
                    value: "vibrant"
                },
                {
                    label: "Expressive",
                    value: "expressive"
                },
                {
                    label: "Muted",
                    value: "muted"
                }
            ]
            onChosen: value => root.editor.setValue("theme_variant", value)
        }
        SettingSlider {
            width: parent.width
            label: "Wallpaper colour choice (0 = dominant)"
            value: root.editor.draft.theme_source
            from: 0
            to: 4
            onChanged: value => root.editor.setValue("theme_source", value)
        }
        Row {
            spacing: 12
            Repeater {
                model: ["accent", "tertiary", "panel", "surface", "text"]
                Column {
                    required property string modelData
                    spacing: 5
                    Rectangle {
                        width: 76
                        height: 46
                        radius: 9
                        color: Theme[parent.modelData]
                        border.width: 1
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14)
                    }
                    SectionLabel {
                        text: parent.modelData
                        font.pixelSize: 11
                    }
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.10)
        }
        SectionHeader {
            text: "Bar colours"
        }
        SettingToggle {
            width: parent.width
            label: "Override bar colours manually"
            value: root.editor.draft.theme_bar_override
            onChanged: value => root.editor.setValue("theme_bar_override", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Manual bar colours are under Bar → Bar appearance. Otherwise the bar uses the shared wallpaper palette."
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Live-reload-capable apps update automatically. Firefox chrome and apps that cache themes use the generated colours when reopened."
        }
    }
}
