import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import "Schema.js" as Schema
import "."

Flickable {
    id: root
    property var editor
    property bool compact: false
    property string addition: "clock"
    property string arrangeScreen: editor.ui.screen || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    readonly property var selected: editor.draft.desktop_widgets.find(w => w.id === editor.selectedWidget) || null
    readonly property var options: selected ? selected.settings : ({})
    clip: true
    contentHeight: body.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }
    Column {
        id: body
        width: Math.min(parent.width - 14, 680)
        spacing: 16
        PageTitle {
            visible: !root.compact
            text: "Desktop widgets"
        }
        BodyText {
            visible: !root.compact
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Place clocks, calendars, monitors and notes directly on the desktop."
        }
        SettingToggle {
            visible: !root.compact
            width: parent.width
            label: "Show desktop widgets"
            value: root.editor.draft.desktop_visible
            onChanged: value => root.editor.setValue("desktop_visible", value)
        }
        BodyText {
            visible: root.compact
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Double-click a desktop widget to show its handles. Drag the grip to move it, or the bottom-right corner to resize it."
        }
        Row {
            visible: !root.compact
            spacing: 8
            Choice {
                value: root.addition
                choices: Schema.desktopTypes.filter(id => id !== "ryoku").map(id => ({
                            label: Schema.names[id],
                            value: id
                        }))
                onChosen: value => root.addition = value
            }
            ActionButton {
                text: "Add widget"
                enabled: root.editor.draft.desktop_widgets.length < 24
                onClicked: root.editor.addDesktop(root.addition)
            }
            Choice {
                visible: Quickshell.screens.length > 1
                value: root.arrangeScreen
                choices: Quickshell.screens.map(screen => ({
                            label: screen.name,
                            value: screen.name
                        }))
                onChosen: value => root.arrangeScreen = value
            }
            ActionButton {
                text: "Arrange on desktop"
                primary: true
                enabled: root.editor.draft.desktop_widgets.length > 0
                onClicked: {
                    if (root.arrangeScreen)
                        root.editor.ui.screen = root.arrangeScreen;
                    root.editor.arranging = true;
                }
            }
        }
        BodyText {
            visible: !root.compact
            text: "Drag widgets and their resize handles in Arrange mode. Changes save automatically; use Undo to revert."
            width: parent.width
            wrapMode: Text.WordWrap
        }
        RyokuWidgetPicker {
            visible: !root.compact
            width: parent.width
            editor: root.editor
        }
        Repeater {
            model: root.compact ? [] : root.editor.draft.desktop_widgets
            MenuRow {
                required property var modelData
                required property int index
                width: body.width
                text: modelData.type === "ryoku" ? (WidgetCatalogue.find(modelData.settings.ryokuId) || {
                        name: modelData.settings.ryokuId
                    }).name : Schema.names[modelData.type] + " " + (index + 1)
                symbol: modelData.type === "ryoku" ? "stage" : modelData.type
                subtext: modelData.width + " × " + modelData.height + " px" + (modelData.monitor ? " · " + (modelData.monitor === "*" ? "all screens" : modelData.monitor) : "")
                active: root.editor.selectedWidget === modelData.id
                onClicked: root.editor.selectedWidget = modelData.id
            }
        }
        BodyText {
            visible: !root.compact && root.editor.draft.desktop_widgets.length === 0
            text: "No widgets yet. Add a clock, calendar, system monitor, battery, media control, or note."
            width: parent.width
            wrapMode: Text.WordWrap
        }
        Column {
            width: parent.width
            spacing: 16
            visible: !!root.selected
            Rectangle {
                width: parent.width
                height: 1
                color: Theme.border
            }
            Text {
                text: root.selected ? Schema.names[root.selected.type] + " settings" : ""
                font.family: Theme.font
                font.pixelSize: Theme.typeSection
                font.weight: Font.DemiBold
                color: Theme.text
            }
            ActionButton {
                text: "Remove widget"
                onClicked: root.editor.removeDesktop(root.editor.selectedWidget)
            }
            Choice {
                width: Math.min(320, parent.width)
                value: root.selected ? (root.selected.monitor || "") : ""
                choices: [
                    {
                        label: "Primary screen",
                        value: ""
                    }
                ].concat(Quickshell.screens.map(screen => ({
                            label: screen.name,
                            value: screen.name
                        }))).concat([
                    {
                        label: "All screens",
                        value: "*"
                    }
                ])
                onChosen: value => root.editor.updateDesktop(root.editor.selectedWidget, {
                        monitor: value
                    })
            }
            SettingToggle {
                width: parent.width
                label: "Match wallpaper automatically"
                value: root.options.autoStyle === true
                onChanged: value => root.editor.desktopOption("autoStyle", value)
            }
            BodyText {
                visible: root.options.autoStyle === true
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Uses the current wallpaper palette, a readable panel and a subtle accent tint."
            }
            Choice {
                visible: root.options.autoStyle !== true
                value: root.options.background || "card"
                choices: [
                    {
                        label: "Panel background",
                        value: "card"
                    },
                    {
                        label: "Transparent · adaptive surface",
                        value: "transparent"
                    }
                ]
                onChosen: value => root.editor.desktopOption("background", value)
            }
            BodyText {
                visible: root.options.autoStyle !== true && (root.options.background || "card") === "transparent"
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Transparent widgets use an adaptive surface: native cards stay native, while the rest get a wallpaper-tinted glass backing. Lower the opacity to let more of the desktop show through."
            }
            SettingSlider {
                visible: root.options.autoStyle !== true
                width: parent.width
                label: "Panel / glass opacity"
                value: root.options.opacity || .9
                from: .2
                to: 1
                step: .01
                percent: true
                onChanged: value => root.editor.desktopOption("opacity", value)
            }
            SettingSlider {
                visible: root.options.autoStyle !== true
                width: parent.width
                label: "Adaptive contrast strength"
                value: root.options.autoStrength === undefined ? .8 : root.options.autoStrength
                from: 0
                to: 1
                step: .05
                percent: true
                onChanged: value => root.editor.desktopOption("autoStrength", value)
            }
            SettingSlider {
                visible: !!root.selected && root.selected.type !== "ryoku"
                width: parent.width
                label: "Text scale"
                value: root.options.fontScale || 1
                from: .7
                to: 1.8
                step: .05
                percent: true
                onChanged: value => root.editor.desktopOption("fontScale", value)
            }
            Repeater {
                model: [
                    {
                        key: "width",
                        label: "Width",
                        min: 160,
                        max: 800,
                        percent: false
                    },
                    {
                        key: "height",
                        label: "Height",
                        min: 100,
                        max: 600,
                        percent: false
                    },
                    {
                        key: "x",
                        label: "Horizontal position",
                        min: 0,
                        max: 1,
                        percent: true
                    },
                    {
                        key: "y",
                        label: "Vertical position",
                        min: 0,
                        max: 1,
                        percent: true
                    }
                ]
                SettingSlider {
                    required property var modelData
                    width: body.width
                    label: modelData.label
                    from: modelData.min
                    to: modelData.max
                    step: modelData.percent ? .01 : 1
                    percent: modelData.percent
                    unit: "px"
                    value: root.selected ? root.selected[modelData.key] : modelData.min
                    onChanged: value => root.editor.desktopValue(modelData.key, value)
                }
            }
            SettingToggle {
                visible: !!root.selected && root.selected.type === "clock"
                width: parent.width
                label: "24-hour clock"
                value: root.options.format24 !== false
                onChanged: value => root.editor.desktopOption("format24", value)
            }
            Choice {
                visible: !!root.selected && root.selected.type === "clock"
                value: root.options.style || "digital"
                choices: [
                    {
                        label: "Digital",
                        value: "digital"
                    },
                    {
                        label: "Stacked",
                        value: "stacked"
                    },
                    {
                        label: "Analog",
                        value: "analog"
                    }
                ]
                onChosen: value => root.editor.desktopOption("style", value)
            }
            Choice {
                visible: !!root.selected && root.selected.type === "calendar"
                value: root.options.calendarStyle || "inherit"
                choices: [
                    {
                        label: "Follow desktop calendar",
                        value: "inherit"
                    },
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
                onChosen: value => root.editor.desktopOption("calendarStyle", value)
            }
            SettingToggle {
                visible: !!root.selected && root.selected.type === "clock"
                width: parent.width
                label: "Show date"
                value: root.options.showDate !== false
                onChanged: value => root.editor.desktopOption("showDate", value)
            }
            SettingToggle {
                visible: !!root.selected && root.selected.type === "clock"
                width: parent.width
                label: "Show seconds"
                value: !!root.options.seconds
                onChanged: value => root.editor.desktopOption("seconds", value)
            }
            Choice {
                visible: !!root.selected && root.selected.type === "clock"
                value: root.options.zone || "local"
                choices: [
                    {
                        label: "Local time",
                        value: "local"
                    },
                    {
                        label: "UTC",
                        value: "utc"
                    }
                ]
                onChosen: value => root.editor.desktopOption("zone", value)
            }
            Controls.TextArea {
                visible: !!root.selected && root.selected.type === "note"
                width: parent.width
                height: 140
                text: root.options.text || ""
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                placeholderText: "Write a note…"
                color: Theme.text
                placeholderTextColor: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeLabel
                selectByMouse: true
                background: Rectangle {
                    color: Theme.surface
                    radius: 8
                    border.width: 1
                    border.color: Theme.border
                }
                onTextChanged: if (activeFocus)
                    root.editor.desktopOption("text", text.slice(0, 4000))
            }
            SettingToggle {
                visible: !!root.selected && root.selected.type === "system"
                width: parent.width
                label: "Show storage usage"
                value: root.options.showStorage !== false
                onChanged: value => root.editor.desktopOption("showStorage", value)
            }
            SettingToggle {
                visible: !!root.selected && root.selected.type === "system"
                width: parent.width
                label: "Show temperature"
                value: root.options.showTemperature !== false
                onChanged: value => root.editor.desktopOption("showTemperature", value)
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }
        Text {
            text: "Automatic layout"
            font.family: Theme.font
            font.pixelSize: Theme.typeSection
            font.weight: Font.DemiBold
            color: Theme.text
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Arrange every desktop widget at once. Grid snapping is respected when the grid is shown."
        }
        Flow {
            width: parent.width
            spacing: 8
            ActionButton {
                text: "Auto arrange"
                onClicked: root.editor.settings.autoLayout("flow")
            }
            ActionButton {
                text: "Tidy grid"
                onClicked: root.editor.settings.autoLayout("grid")
            }
            ActionButton {
                text: "Row"
                onClicked: root.editor.settings.autoLayout("row")
            }
            ActionButton {
                text: "Column"
                onClicked: root.editor.settings.autoLayout("column")
            }
            ActionButton {
                text: "Fit sizes"
                onClicked: root.editor.settings.fitWidgets()
            }
        }
        Flow {
            width: parent.width
            spacing: 8
            ActionButton {
                text: "Left"
                onClicked: root.editor.settings.alignWidgets("left")
            }
            ActionButton {
                text: "Centre"
                onClicked: root.editor.settings.alignWidgets("centre")
            }
            ActionButton {
                text: "Right"
                onClicked: root.editor.settings.alignWidgets("right")
            }
            ActionButton {
                text: "Top"
                onClicked: root.editor.settings.alignWidgets("top")
            }
            ActionButton {
                text: "Middle"
                onClicked: root.editor.settings.alignWidgets("middle")
            }
            ActionButton {
                text: "Bottom"
                onClicked: root.editor.settings.alignWidgets("bottom")
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }
        Text {
            text: "Automatic appearance"
            font.family: Theme.font
            font.pixelSize: Theme.typeSection
            font.weight: Font.DemiBold
            color: Theme.text
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Recolour and shade widgets for the current wallpaper palette, keeping panels readable."
        }
        Flow {
            width: parent.width
            spacing: 8
            ActionButton {
                text: "Auto-style all"
                primary: true
                onClicked: root.editor.settings.setWidgetAutoStyle(true)
            }
            ActionButton {
                text: "Use custom styles"
                onClicked: root.editor.settings.setWidgetAutoStyle(false)
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }
        Text {
            text: "Desktop grid"
            font.family: Theme.font
            font.pixelSize: Theme.typeSection
            font.weight: Font.DemiBold
            color: Theme.text
        }
        SettingToggle {
            width: parent.width
            label: "Show desktop grid"
            value: root.editor.draft.desktop_grid
            onChanged: value => root.editor.setValue("desktop_grid", value)
        }
        SettingSlider {
            visible: root.editor.draft.desktop_grid
            width: parent.width
            label: "Grid spacing"
            from: 20
            to: 120
            step: 10
            unit: "px"
            value: root.editor.draft.desktop_grid_size
            onChanged: value => root.editor.setValue("desktop_grid_size", Math.round(value))
        }
        BodyText {
            visible: root.editor.draft.desktop_grid
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Widgets snap to the grid when moved."
        }
        SettingSlider {
            visible: !root.compact
            width: parent.width
            label: "System monitor update interval"
            from: 2
            to: 15
            unit: "s"
            value: root.editor.draft.monitor_interval
            onChanged: value => root.editor.setValue("monitor_interval", value)
        }
        BodyText {
            visible: !root.compact
            text: "Monitoring runs only while a system monitor widget or panel is in use."
            width: parent.width
            wrapMode: Text.WordWrap
        }
    }
}
