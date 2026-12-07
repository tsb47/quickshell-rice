import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import "."

Flickable {
    id: root
    property var editor
    property var fonts: ["Noto Sans", "JetBrainsMono Nerd Font"]
    property bool fontsLoaded: false
    property bool showAllFonts: false
    function commonFont(name) {
        if (!name.startsWith("Noto "))
            return true;
        return ["Noto Sans", "Noto Serif", "Noto Sans Mono", "Noto Color Emoji", "Noto Emoji"].indexOf(name) >= 0;
    }
    readonly property var commonFonts: root.fonts.filter(commonFont)
    readonly property var options: editor.draft.bar_widget_settings
    clip: true
    contentHeight: body.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }
    function option(name, key, value) {
        const data = JSON.parse(JSON.stringify(editor.draft.bar_widget_settings));
        data[name] = Object.assign({}, data[name] || {}, {
            [key]: value
        });
        editor.setValue("bar_widget_settings", data);
    }
    Process {
        running: root.visible && !root.fontsLoaded
        command: ["/usr/bin/python3", Quickshell.env("RICE_THEME_HELPER") || Paths.helper("rice-theme"), "fonts"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text);
                    if (list.length)
                        root.fonts = list;
                } catch (e) {}
                root.fontsLoaded = true;
            }
        }
        onExited: root.fontsLoaded = true
    }
    Column {
        id: body
        width: Math.min(parent.width - 14, 680)
        spacing: 18
        PageTitle {
            text: "Styles & fonts"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Typography for the desktop shell and, optionally, the whole system."
        }

        SectionHeader {
            text: "System & desktop font"
        }
        FontPicker {
            width: 360
            fonts: root.fonts
            commonFonts: root.commonFonts
            showAll: root.showAllFonts
            value: root.editor.draft.ui_font_family
            onChosen: value => root.editor.setValue("ui_font_family", value)
        }
        SettingToggle {
            width: parent.width
            label: "Show every installed font family"
            value: root.showAllFonts
            onChanged: value => root.showAllFonts = value
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Type any family name to search all installed fonts. Noto writing-system and language variants stay hidden from browsing until you search or enable this."
        }
        SettingSlider {
            width: parent.width
            label: "Application font size"
            from: 8
            to: 18
            unit: "pt"
            value: root.editor.draft.ui_font_size || 11
            onChanged: value => root.editor.setValue("ui_font_size", value)
        }
        SettingToggle {
            width: parent.width
            label: "Apply this font across the whole system"
            value: root.editor.draft.theme_font_override
            onChanged: value => root.editor.setValue("theme_font_override", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Uses GTK and supported toolkit settings. Terminals, app-specific fonts and document content keep their own choices. Turning this off stops future font updates; the current system font stays until changed elsewhere."
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.ink(0.10)
        }

        SectionHeader {
            text: "Clock and numeric font"
        }
        FontPicker {
            width: 360
            fonts: root.fonts
            commonFonts: root.commonFonts
            showAll: root.showAllFonts
            value: root.editor.draft.mono_font_family
            onChosen: value => root.editor.setValue("mono_font_family", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Used for the clock, timers, percentages and other tabular read-outs."
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.ink(0.10)
        }

        SectionHeader {
            text: "Workspace switcher"
        }
        Choice {
            value: root.options.workspaces.style || "minimal"
            choices: ModuleSettings.workspaceStyles
            onChosen: value => root.option("workspaces", "style", value)
        }
        SectionHeader {
            text: "Bar clock"
        }
        Choice {
            value: root.options.clock.style || "digital"
            choices: [
                {
                    label: "Digital",
                    value: "digital"
                },
                {
                    label: "Stacked time and date",
                    value: "stacked"
                },
                {
                    label: "Analog face",
                    value: "analog"
                }
            ]
            onChosen: value => ModuleSettings.setClockFormat(root.editor.settings, value === "digital" ? (root.options.clock.showDate ? "date" : root.options.clock.format24 !== false ? "24" : "12") : value)
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.ink(0.10)
        }

        SectionHeader {
            text: "Calendar"
        }
        Choice {
            value: root.editor.draft.calendar_style
            choices: [
                {
                    label: "Month",
                    value: "month"
                },
                {
                    label: "Compact month",
                    value: "compact"
                },
                {
                    label: "Week",
                    value: "week"
                }
            ]
            onChosen: value => root.editor.setValue("calendar_style", value)
        }
        Choice {
            value: root.editor.draft.calendar_theme
            choices: [
                {
                    label: "Filled today marker",
                    value: "filled"
                },
                {
                    label: "Outlined today marker",
                    value: "outline"
                },
                {
                    label: "Soft today marker",
                    value: "soft"
                }
            ]
            onChosen: value => root.editor.setValue("calendar_theme", value)
        }
        Choice {
            value: root.editor.draft.calendar_week_start
            choices: [
                {
                    label: "Week starts Monday",
                    value: "monday"
                },
                {
                    label: "Week starts Sunday",
                    value: "sunday"
                }
            ]
            onChosen: value => root.editor.setValue("calendar_week_start", value)
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.ink(0.10)
        }
        ActionButton {
            text: "Launcher themes and styles…"
            onClicked: root.editor.tab = "launcher"
        }
    }
}
