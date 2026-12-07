import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import "Schema.js" as Schema
import "."

Item {
    id: root
    property var editor
    property string selected: editor.ui.selectedBarModule
    property string section: "display"
    property string mode: "buttons"
    onModeChanged: if (mode === "appearance")
        arranging = false
    property string addition: available.length ? available[0] : ""
    property bool arranging: false
    property bool advancedAppearance: false
    readonly property var draft: editor.draft
    readonly property var all: draft.bar_layout.left.concat(draft.bar_layout.center, draft.bar_layout.right)
    onAllChanged: if (all.length && all.indexOf(selected) < 0)
        selected = all[0]
    readonly property var available: Schema.barTypes.filter(id => all.indexOf(id) < 0)
    onAvailableChanged: if (available.indexOf(addition) < 0)
        addition = available[0] || ""
    readonly property var options: ModuleSettings.options(selected, draft.bar_widget_settings)
    readonly property string displayMode: ModuleSettings.labelMode(selected, options)
    onSelectedChanged: if (editor && editor.ui) {
        editor.ui.selectedBarModule = selected;
        section = "display";
        mode = "buttons";
    }
    Connections {
        target: root.editor.ui
        function onSelectedBarModuleChanged() {
            root.selected = root.editor.ui.selectedBarModule;
        }
    }
    function option(key, value) {
        const data = Schema.clone(draft.bar_widget_settings);
        data[selected] = Object.assign({}, data[selected] || {}, {
            [key]: value
        });
        editor.setValue("bar_widget_settings", data);
    }
    function zoneFor(id) {
        return ["left", "center", "right"].find(z => draft.bar_layout[z].indexOf(id) >= 0) || "right";
    }
    function move(id, zone, index) {
        const layout = Schema.clone(draft.bar_layout);
        const old = layout[zone].indexOf(id);
        ["left", "center", "right"].forEach(z => layout[z] = layout[z].filter(v => v !== id));
        if (index === undefined)
            index = layout[zone].length;
        if (old >= 0 && old < index)
            index--;
        layout[zone].splice(Math.max(0, Math.min(index, layout[zone].length)), 0, id);
        editor.setValue("bar_layout", layout);
        selected = id;
    }
    function remove(id) {
        if (id === undefined)
            id = selected;
        const layout = Schema.clone(draft.bar_layout);
        ["left", "center", "right"].forEach(z => layout[z] = layout[z].filter(v => v !== id));
        editor.setValue("bar_layout", layout);
        selected = all[0] || "";
    }
    function resetSelected() {
        const data = Schema.clone(draft.bar_widget_settings);
        delete data[selected];
        editor.setValue("bar_widget_settings", data);
    }
    function preset(value) {
        const p = {
            compact: {
                bar_height: 30,
                bar_font_size: 12,
                bar_icon_size: 16,
                bar_padding: 4,
                bar_group_gap: 8
            },
            balanced: {
                bar_height: 38,
                bar_font_size: 13,
                bar_icon_size: 18,
                bar_padding: 6,
                bar_group_gap: 12
            },
            spacious: {
                bar_height: 46,
                bar_font_size: 14,
                bar_icon_size: 20,
                bar_padding: 10,
                bar_group_gap: 18
            }
        }[value];
        if (p)
            editor.settings.patch(p);
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                text: "Buttons"
                primary: root.mode === "buttons"
                onClicked: root.mode = "buttons"
            }
            ActionButton {
                text: "Bar appearance"
                primary: root.mode === "appearance"
                onClicked: root.mode = "appearance"
            }
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                text: root.arranging ? "Done arranging" : "Arrange buttons"
                onClicked: root.arranging = !root.arranging
            }
        }
        BarPreview {
            draft: root.draft
            onPicked: id => {
                root.selected = id;
                root.mode = "buttons";
            }
        }

        BarLayoutEditor {
            Layout.fillWidth: true
            Layout.preferredHeight: 180
            visible: root.arranging
            layout: root.draft.bar_layout
            selected: root.selected
            onPicked: id => root.selected = id
            onMoved: (id, zone, index) => root.move(id, zone, index)
            onRemoved: id => root.remove(id)
        }
        RowLayout {
            visible: root.mode === "buttons"
            Layout.fillWidth: true
            Choice {
                Layout.fillWidth: true
                value: root.selected
                choices: root.all.map(id => ({
                            label: Schema.names[id],
                            value: id
                        }))
                onChosen: value => root.selected = value
            }
            ActionButton {
                text: "Remove"
                symbol: "close"
                enabled: root.all.indexOf(root.selected) >= 0
                tooltip: "Remove the selected item from the bar. Undo restores it."
                onClicked: root.remove()
            }
            Choice {
                value: root.addition
                choices: root.available.map(id => ({
                            label: Schema.names[id],
                            value: id
                        }))
                onChosen: value => root.addition = value
            }
            ActionButton {
                text: "Pin button"
                enabled: root.available.indexOf(root.addition) >= 0
                onClicked: root.move(root.addition, "right")
            }
        }
        Flow {
            visible: root.mode === "buttons" && root.all.length > 0
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [
                    {
                        id: "display",
                        label: "Display"
                    },
                    {
                        id: "actions",
                        label: "Actions"
                    },
                    {
                        id: "visibility",
                        label: "Visibility"
                    },
                    {
                        id: "advanced",
                        label: "Advanced"
                    }
                ]
                ActionButton {
                    required property var modelData
                    text: modelData.label
                    primary: root.section === modelData.id
                    onClicked: root.section = modelData.id
                }
            }
        }
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: body.implicitHeight + 24
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar {
                active: true
            }
            Column {
                id: body
                width: parent.width - 14
                spacing: 16
                SectionLabel {
                    visible: root.mode === "buttons" && root.all.length === 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "No bar items. Choose an item above and pin it, or use Undo."
                }
                Column {
                    width: parent.width
                    spacing: 12
                    visible: root.mode === "buttons" && root.all.indexOf(root.selected) >= 0
                    Text {
                        text: Schema.names[root.selected] + " · " + root.section.charAt(0).toUpperCase() + root.section.slice(1)
                        font.family: Theme.font
                        font.pixelSize: Theme.typeHeading
                        color: Theme.text
                    }
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.section === "display"
                        Choice {
                            visible: ModuleSettings.displayChoices(root.selected).length > 0
                            width: Math.min(320, parent.width)
                            value: root.displayMode
                            choices: ModuleSettings.displayChoices(root.selected)
                            onChosen: value => root.option("display", value)
                        }
                        Choice {
                            visible: root.selected === "title"
                            value: root.options.titleMode
                            choices: [
                                {
                                    label: "Window title",
                                    value: "title"
                                },
                                {
                                    label: "Application name",
                                    value: "app"
                                },
                                {
                                    label: "App and title",
                                    value: "both"
                                }
                            ]
                            onChosen: value => root.option("titleMode", value)
                        }
                        SectionLabel {
                            visible: root.selected === "title"
                            text: "Window switcher"
                        }
                        Choice {
                            visible: root.selected === "title"
                            width: Math.min(320, parent.width)
                            value: root.options.sortMode || "workspace"
                            choices: [
                                {
                                    label: "Sort by workspace",
                                    value: "workspace"
                                },
                                {
                                    label: "Recently used",
                                    value: "recent"
                                },
                                {
                                    label: "Application",
                                    value: "app"
                                },
                                {
                                    label: "Window title",
                                    value: "title"
                                }
                            ]
                            onChosen: value => root.option("sortMode", value)
                        }
                        SettingToggle {
                            visible: root.selected === "title"
                            width: parent.width
                            label: "Group windows by workspace"
                            value: root.options.groupWorkspaces !== false
                            onChanged: value => root.option("groupWorkspaces", value)
                        }
                        SettingToggle {
                            visible: root.selected === "title"
                            width: parent.width
                            label: "Show app name in rows"
                            value: root.options.showApp !== false
                            onChanged: value => root.option("showApp", value)
                        }
                        SettingToggle {
                            visible: root.selected === "title"
                            width: parent.width
                            label: "Show workspace in rows"
                            value: root.options.showWorkspace !== false
                            onChanged: value => root.option("showWorkspace", value)
                        }
                        SettingToggle {
                            visible: root.selected === "title"
                            width: parent.width
                            label: "Highlight the focused window"
                            value: root.options.showActive !== false
                            onChanged: value => root.option("showActive", value)
                        }
                        SettingToggle {
                            visible: root.selected === "title"
                            width: parent.width
                            label: "Show close buttons"
                            value: root.options.showClose !== false
                            onChanged: value => root.option("showClose", value)
                        }
                        SettingToggle {
                            visible: root.selected === "title"
                            width: parent.width
                            label: "Include special workspaces"
                            value: root.options.includeSpecial === true
                            onChanged: value => root.option("includeSpecial", value)
                        }
                        Choice {
                            visible: root.selected === "title"
                            width: Math.min(320, parent.width)
                            value: root.options.scope || "all"
                            choices: [
                                {
                                    label: "All workspaces",
                                    value: "all"
                                },
                                {
                                    label: "Current workspace only",
                                    value: "current"
                                }
                            ]
                            onChosen: value => root.option("scope", value)
                        }
                        SectionLabel {
                            visible: root.selected === "title"
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Up/Down select · Enter focuses · Esc closes. Close buttons remove windows from the switcher."
                        }
                        Choice {
                            visible: root.selected === "workspaces"
                            value: root.options.style
                            choices: ModuleSettings.workspaceStyles
                            onChosen: value => root.option("style", value)
                        }
                        SettingSlider {
                            visible: root.selected === "workspaces"
                            width: parent.width
                            label: "Always-visible workspaces"
                            from: 1
                            to: 10
                            value: root.options.base || 4
                            onChanged: value => root.option("base", value)
                        }
                        Choice {
                            visible: root.selected === "clock"
                            width: Math.min(320, parent.width)
                            value: ModuleSettings.clockFormat(root.options)
                            choices: ModuleSettings.clockFormats
                            onChosen: value => ModuleSettings.setClockFormat(root.editor.settings, value)
                        }
                        SettingToggle {
                            visible: root.selected === "clock" && root.options.style !== "analog"
                            width: parent.width
                            label: "24-hour time"
                            value: root.options.format24 !== false
                            onChanged: value => root.option("format24", value)
                        }
                        SettingToggle {
                            visible: root.selected === "clock" && root.options.style !== "analog"
                            width: parent.width
                            label: "Show date"
                            value: !!root.options.showDate
                            onChanged: value => root.option("showDate", value)
                        }
                        SettingToggle {
                            visible: root.selected === "clock"
                            width: parent.width
                            label: "Show seconds"
                            value: !!root.options.seconds
                            onChanged: value => root.option("seconds", value)
                        }
                        Choice {
                            visible: root.selected === "clock"
                            value: root.options.zone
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
                            onChosen: value => root.option("zone", value)
                        }
                        Choice {
                            visible: root.selected === "weather"
                            width: Math.min(320, parent.width)
                            value: root.options.unit || ""
                            choices: [
                                {
                                    label: "Automatic units",
                                    value: ""
                                },
                                {
                                    label: "Metric (°C)",
                                    value: "metric"
                                },
                                {
                                    label: "Imperial (°F)",
                                    value: "imperial"
                                }
                            ]
                            onChosen: value => root.option("unit", value)
                        }
                        SettingToggle {
                            visible: root.selected === "weather"
                            width: parent.width
                            label: "Show temperature next to the weather icon"
                            value: root.options.showTemperature !== false
                            onChanged: value => root.option("showTemperature", value)
                        }
                        SettingSlider {
                            visible: root.selected === "weather"
                            width: parent.width
                            label: "Refresh weather every"
                            from: 5
                            to: 60
                            step: 5
                            unit: " min"
                            value: root.options.refreshMinutes || 15
                            onChanged: value => root.option("refreshMinutes", value)
                        }
                        Field {
                            visible: root.selected === "weather"
                            width: parent.width
                            text: root.options.location || ""
                            placeholderText: "Location, e.g. Wellington or 41.28,-174.77 (blank = auto-detect)"
                            onEditingFinished: root.option("location", text.trim())
                        }
                        SettingToggle {
                            visible: root.selected === "clock"
                            width: parent.width
                            label: "Keep clock itself centred on screen"
                            value: root.draft.bar_clock_centered
                            onChanged: value => root.editor.setValue("bar_clock_centered", value)
                        }
                        SectionLabel {
                            visible: ["help", "stage", "settings", "terminal", "power", "dictation"].indexOf(root.selected) >= 0
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "This button uses a compact icon. Status text appears when useful, such as while dictation is recording."
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.section === "actions"
                        SectionLabel {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: ModuleSettings.actions(root.selected) + (root.selected === "clock" ? "\nClock configuration is also available in the calendar." : "\nRight-click: options and Configure this button.")
                        }
                        Choice {
                            visible: ModuleSettings.page(root.selected).length > 0
                            width: Math.min(340, parent.width)
                            value: root.options.clickAction
                            choices: [
                                {
                                    label: "Left-click: usual action",
                                    value: "default"
                                },
                                {
                                    label: "Left-click: full settings",
                                    value: "settings"
                                }
                            ].concat(["dictation", "notifications"].indexOf(root.selected) >= 0 ? [
                                {
                                    label: "Left-click: quick controls",
                                    value: "controls"
                                }
                            ] : [])
                            onChosen: value => root.option("clickAction", value)
                        }
                        SettingSlider {
                            visible: root.selected === "audio"
                            width: parent.width
                            label: "Scroll volume step"
                            from: 1
                            to: 10
                            unit: "%"
                            value: root.options.step || 5
                            onChanged: value => root.option("step", value)
                        }
                        SectionLabel {
                            visible: root.selected === "clock"
                            text: "Formats included in right-click cycling"
                        }
                        Flow {
                            visible: root.selected === "clock"
                            width: parent.width
                            spacing: 6
                            Repeater {
                                model: ModuleSettings.clockFormats
                                ActionButton {
                                    required property var modelData
                                    text: modelData.label
                                    primary: (root.options.cycle || ["24", "12", "date", "stacked", "analog"]).indexOf(modelData.value) >= 0
                                    onClicked: {
                                        let list = (root.options.cycle || ["24", "12", "date", "stacked", "analog"]).slice();
                                        let i = list.indexOf(modelData.value);
                                        if (i < 0)
                                            list.push(modelData.value);
                                        else if (list.length > 1)
                                            list.splice(i, 1);
                                        root.option("cycle", list);
                                    }
                                }
                            }
                        }
                        ActionButton {
                            visible: ModuleSettings.page(root.selected).length > 0
                            text: "Open " + Schema.names[root.selected] + " settings…"
                            onClicked: root.editor.ui.settingsTo(ModuleSettings.page(root.selected))
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.section === "visibility"
                        Choice {
                            width: Math.min(340, parent.width)
                            value: root.options.visibility
                            choices: [
                                {
                                    label: "Keep visible",
                                    value: "keep"
                                },
                                {
                                    label: "Automatic · overflow when crowded",
                                    value: "auto"
                                },
                                {
                                    label: "More menu",
                                    value: "overflow"
                                }
                            ].concat(["media", "bluetooth", "battery", "dictation"].indexOf(root.selected) >= 0 ? [
                                {
                                    label: root.selected === "bluetooth" ? "Only when connected" : root.selected === "media" ? "Only when playing / available" : "Only when active / available",
                                    value: "active"
                                }
                            ] : [])
                            onChosen: value => root.option("visibility", value)
                        }
                        SectionLabel {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Automatic moves lower-priority controls into More when space is limited. Keep visible gives this control preference; More menu keeps the bar quiet."
                        }
                        Choice {
                            value: root.zoneFor(root.selected)
                            choices: [
                                {
                                    label: "Left group",
                                    value: "left"
                                },
                                {
                                    label: "Centre group",
                                    value: "center"
                                },
                                {
                                    label: "Right group",
                                    value: "right"
                                }
                            ]
                            onChosen: value => root.move(root.selected, value)
                        }
                        Row {
                            spacing: 8
                            ActionButton {
                                text: "Move earlier"
                                onClicked: {
                                    const z = root.zoneFor(root.selected);
                                    root.move(root.selected, z, Math.max(0, root.draft.bar_layout[z].indexOf(root.selected) - 1));
                                }
                            }
                            ActionButton {
                                text: "Move later"
                                onClicked: {
                                    const z = root.zoneFor(root.selected);
                                    root.move(root.selected, z, root.draft.bar_layout[z].indexOf(root.selected) + 2);
                                }
                            }
                            ActionButton {
                                text: "Unpin"
                                onClicked: root.remove()
                            }
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.section === "advanced"
                        SettingSlider {
                            width: parent.width
                            label: "Overflow priority within its visibility group"
                            from: 0
                            to: 100
                            value: root.options.priority
                            onChanged: value => root.option("priority", value)
                        }
                        SettingSlider {
                            visible: ["title", "media", "network"].indexOf(root.selected) >= 0 && (root.selected === "title" || root.displayMode !== "icon")
                            width: parent.width
                            label: "Maximum label width"
                            from: 40
                            to: 400
                            unit: "px"
                            value: root.options.maxWidth
                            onChanged: value => root.option("maxWidth", value)
                        }
                        ActionButton {
                            text: "Reset this button"
                            onClicked: root.resetSelected()
                        }
                    }
                }
                Column {
                    width: parent.width
                    spacing: 14
                    visible: root.mode === "appearance"
                    SettingToggle {
                        width: parent.width
                        label: "Show bar"
                        value: root.draft.bar_visible
                        onChanged: value => root.editor.setValue("bar_visible", value)
                    }
                    SettingToggle {
                        width: parent.width
                        label: "Automatically hide the bar"
                        value: root.draft.bar_autohide
                        onChanged: value => root.editor.setValue("bar_autohide", value)
                    }
                    SectionLabel {
                        visible: root.draft.bar_autohide
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Move to the " + root.draft.bar_position + " screen edge to reveal it. Stage keeps the bar visible while editing; close Stage to try autohide."
                    }
                    SettingSlider {
                        visible: root.draft.bar_autohide
                        width: parent.width
                        label: "Hide delay after the pointer leaves"
                        from: 250
                        to: 2000
                        step: 50
                        unit: "ms"
                        value: root.draft.bar_hide_delay
                        onChanged: value => root.editor.setValue("bar_hide_delay", value)
                    }
                    Row {
                        spacing: 8
                        Choice {
                            value: root.draft.bar_position
                            choices: [
                                {
                                    label: "Top",
                                    value: "top"
                                },
                                {
                                    label: "Bottom",
                                    value: "bottom"
                                }
                            ]
                            onChosen: value => root.editor.setValue("bar_position", value)
                        }
                        Choice {
                            value: root.draft.bar_style
                            choices: [
                                {
                                    label: "Solid edge-to-edge",
                                    value: "solid"
                                },
                                {
                                    label: "Floating panel",
                                    value: "floating"
                                },
                                {
                                    label: "Separate islands",
                                    value: "islands"
                                }
                            ]
                            onChosen: value => {
                                root.editor.setValue("bar_style", value);
                                if (value !== "solid" && !root.draft.bar_link_windows)
                                    root.editor.setValue("bar_link_windows", true);
                            }
                        }
                    }
                    Choice {
                        value: root.draft.bar_hover_style || "soft"
                        choices: [
                            {
                                label: "Soft tint (neutral)",
                                value: "soft"
                            },
                            {
                                label: "Accent tint",
                                value: "accent"
                            },
                            {
                                label: "Accent underline",
                                value: "underline"
                            },
                            {
                                label: "Outlined pill",
                                value: "pill"
                            },
                            {
                                label: "Glow",
                                value: "glow"
                            },
                            {
                                label: "Dot",
                                value: "dot"
                            },
                            {
                                label: "None",
                                value: "none"
                            }
                        ]
                        onChosen: value => root.editor.setValue("bar_hover_style", value)
                    }
                    SectionLabel {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Hover feedback for every bar button. Soft tint stays neutral; accent options use the theme colour."
                    }
                    Choice {
                        visible: root.draft.bar_style === "islands"
                        value: root.draft.bar_island_mode
                        choices: [
                            {
                                label: "Grouped islands",
                                value: "groups"
                            },
                            {
                                label: "Individual capsules",
                                value: "modules"
                            }
                        ]
                        onChosen: value => root.editor.setValue("bar_island_mode", value)
                    }
                    SectionLabel {
                        text: "Size presets"
                    }
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: [
                                {
                                    label: "Compact",
                                    id: "compact"
                                },
                                {
                                    label: "Balanced",
                                    id: "balanced"
                                },
                                {
                                    label: "Spacious",
                                    id: "spacious"
                                }
                            ]
                            ActionButton {
                                required property var modelData
                                text: modelData.label
                                onClicked: root.preset(modelData.id)
                            }
                        }
                    }
                    SettingSlider {
                        width: parent.width
                        label: "Custom bar height · minimum for content is automatic"
                        from: 30
                        to: 64
                        unit: "px"
                        value: root.draft.bar_height
                        onChanged: value => root.editor.setValue("bar_height", value)
                    }
                    SettingToggle {
                        width: parent.width
                        label: "Link bar spacing to windows"
                        value: root.draft.bar_link_windows
                        onChanged: value => root.editor.setValue("bar_link_windows", value)
                    }
                    SettingToggle {
                        width: parent.width
                        label: "Show on every monitor"
                        value: root.draft.bar_all_monitors
                        onChanged: value => root.editor.setValue("bar_all_monitors", value)
                    }
                    SettingToggle {
                        width: parent.width
                        label: "Hide for fullscreen windows"
                        value: root.draft.bar_hide_fullscreen
                        onChanged: value => root.editor.setValue("bar_hide_fullscreen", value)
                    }
                    ActionButton {
                        text: root.advancedAppearance ? "Hide detailed appearance" : "Detailed geometry, typography & colours"
                        onClicked: root.advancedAppearance = !root.advancedAppearance
                    }
                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.advancedAppearance
                        SectionLabel {
                            visible: root.draft.bar_style === "solid" || root.draft.link_rounding !== false || root.draft.bar_link_windows || root.draft.bar_style === "islands"
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: root.draft.bar_style === "solid" ? "Solid bars use zero outer margins and square corners." : root.draft.link_rounding !== false ? "Corner radius follows the linked interface rounding in Window appearance. Islands also match the window gaps." : "Bar corner radius is independent. Linking spacing matches the window gaps: outer spacing follows gaps_out and spacing between islands follows gaps_in."
                        }
                        Repeater {
                            model: [
                                {
                                    key: "bar_radius",
                                    label: "Corner radius",
                                    min: 0,
                                    max: 30
                                },
                                {
                                    key: "bar_margin_x",
                                    label: "Side margins",
                                    min: 0,
                                    max: 48
                                },
                                {
                                    key: "bar_margin_y",
                                    label: "Edge gap",
                                    min: 0,
                                    max: 32
                                },
                                {
                                    key: "bar_font_size",
                                    label: "Text size",
                                    min: 10,
                                    max: 18
                                },
                                {
                                    key: "bar_icon_size",
                                    label: "Icon size",
                                    min: 14,
                                    max: 26
                                },
                                {
                                    key: "bar_spacing",
                                    label: "Button spacing",
                                    min: 0,
                                    max: 12
                                },
                                {
                                    key: "bar_padding",
                                    label: "Internal padding",
                                    min: 2,
                                    max: 16
                                },
                                {
                                    key: "bar_group_gap",
                                    label: "Group spacing",
                                    min: 4,
                                    max: 40
                                },
                                {
                                    key: "bar_border",
                                    label: "Border thickness",
                                    min: 0,
                                    max: 4
                                },
                                {
                                    key: "bar_window_gap",
                                    label: "Window clearance",
                                    min: 0,
                                    max: 32
                                }
                            ]
                            SettingSlider {
                                required property var modelData
                                readonly property bool geometry: ["bar_radius", "bar_margin_x", "bar_margin_y"].indexOf(modelData.key) >= 0
                                readonly property bool linkedGeometry: modelData.key === "bar_radius" ? root.draft.link_rounding !== false : (root.draft.bar_link_windows || root.draft.bar_style === "islands") && ["bar_margin_x", "bar_margin_y"].indexOf(modelData.key) >= 0
                                readonly property bool linkedGroup: root.draft.bar_style === "islands" && root.draft.bar_island_mode === "groups" && modelData.key === "bar_group_gap"
                                readonly property bool linkedSpacing: root.draft.bar_style === "islands" && root.draft.bar_island_mode === "modules" && modelData.key === "bar_spacing"
                                readonly property bool linked: linkedGeometry || linkedGroup || linkedSpacing
                                readonly property real linkedValue: modelData.key === "bar_radius" ? root.draft.rounding : (modelData.key === "bar_group_gap" || modelData.key === "bar_spacing") ? root.draft.gaps_in : root.draft.gaps_out
                                width: body.width
                                label: modelData.label + (linked ? " · linked" : "")
                                enabled: !(geometry && root.draft.bar_style === "solid") && !linked
                                from: modelData.min
                                to: modelData.max
                                unit: "px"
                                value: linked ? linkedValue : (geometry && root.draft.bar_style === "solid" ? 0 : root.draft[modelData.key])
                                onChanged: value => root.editor.setValue(modelData.key, value)
                            }
                        }
                        SettingSlider {
                            width: parent.width
                            label: "Background opacity"
                            from: .5
                            to: 1
                            step: .01
                            percent: true
                            value: root.draft.bar_opacity
                            onChanged: value => root.editor.setValue("bar_opacity", value)
                        }
                        SettingToggle {
                            width: parent.width
                            label: "Override wallpaper colours"
                            value: root.draft.theme_bar_override
                            onChanged: value => root.editor.setValue("theme_bar_override", value)
                        }
                        Repeater {
                            model: [
                                {
                                    key: "bar_background",
                                    label: "Background"
                                },
                                {
                                    key: "bar_accent",
                                    label: "Accent"
                                }
                            ]
                            Column {
                                required property var modelData
                                width: parent.width
                                spacing: 8
                                visible: root.draft.theme_bar_override
                                SectionLabel {
                                    text: parent.modelData.label
                                }
                                Field {
                                    width: 160
                                    text: root.draft[parent.modelData.key]
                                    validator: RegularExpressionValidator {
                                        regularExpression: /#[0-9a-fA-F]{6}/
                                    }
                                    onTextEdited: if (acceptableInput)
                                        root.editor.setValue(parent.modelData.key, text)
                                }
                                ColourPicker {
                                    width: parent.width
                                    recent: root.draft.recent_colours
                                    value: root.draft[parent.modelData.key]
                                    onChosen: value => root.editor.setValue(parent.modelData.key, value)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
