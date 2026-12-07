import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import "."
import "Schema.js" as Schema

Flickable {
    id: root
    property var editor
    readonly property var draft: editor.draft
    readonly property var allApps: DesktopEntries.applications ? DesktopEntries.applications.values : []
    readonly property var providers: [
        {
            id: "apps",
            label: "Apps"
        },
        {
            id: "windows",
            label: "Windows"
        },
        {
            id: "files",
            label: "Files"
        },
        {
            id: "settings",
            label: "Settings"
        },
        {
            id: "actions",
            label: "Actions"
        },
        {
            id: "web",
            label: "Web"
        },
        {
            id: "calc",
            label: "Calculator"
        },
        {
            id: "clipboard",
            label: "Clipboard"
        },
        {
            id: "commands",
            label: "Commands"
        }
    ]
    readonly property var filteredApps: {
        var query = String(appSearch.text || "").toLowerCase().trim();
        var out = [];
        for (var i = 0; i < allApps.length; i++) {
            var entry = allApps[i];
            if (!entry || entry.noDisplay || !entry.name)
                continue;
            if (query.length > 0 && (entry.name + " " + (entry.genericName || "") + " " + (entry.comment || "")).toLowerCase().indexOf(query) < 0)
                continue;
            out.push(entry);
        }
        out.sort(function (a, b) {
            var ap = root.isPinned(a.id) ? 0 : 1;
            var bp = root.isPinned(b.id) ? 0 : 1;
            return ap - bp || String(a.name || "").localeCompare(String(b.name || ""));
        });
        return out;
    }

    clip: true
    contentHeight: body.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }

    function isPinned(id) {
        var list = root.draft.launcher_pinned_apps || [];
        return Array.isArray(list) && list.indexOf(id) >= 0;
    }

    function isHidden(id) {
        var list = root.draft.launcher_hidden_apps || [];
        return Array.isArray(list) && list.indexOf(id) >= 0;
    }

    function toggleList(key, id) {
        var list = Array.isArray(root.draft[key]) ? root.draft[key].slice() : [];
        var index = list.indexOf(id);
        if (index >= 0)
            list.splice(index, 1);
        else
            list.push(id);
        root.editor.setValue(key, list);
    }

    function setProvider(id, value) {
        var next = Object.assign({}, root.draft.launcher_providers || {});
        next[id] = value;
        root.editor.setValue("launcher_providers", next);
    }

    function resetLauncher() {
        var next = {};
        Object.keys(Schema.defaults).forEach(function (key) {
            if (key.indexOf("launcher_") === 0)
                next[key] = JSON.parse(JSON.stringify(Schema.defaults[key]));
        });
        root.editor.settings.patch(next);
    }

    function tryLauncher() {
        root.editor.requestClose();
        Quickshell.execDetached([Quickshell.env("RICE_LAUNCHER_HELPER") || Paths.helper("rice-launcher")]);
    }

    function clearHistory() {
        Quickshell.execDetached(["qs", "-p", Quickshell.env("HOME") + "/.config/quickshell/rice", "ipc", "call", "rice", "launcherClearHistory"]);
    }

    Column {
        id: body
        width: Math.min(parent.width - 14, 720)
        spacing: 16

        Text {
            text: "Rice Runner"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeTitle
            font.weight: Font.DemiBold
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Super+Space or Super+D opens the native runner. Search apps first, then windows, recent files, settings and actions. Prefixes jump straight to a mode: ? web, = calculator, > command, : settings, @ files, ; clipboard, / actions, # windows."
        }

        Row {
            spacing: 8
            ActionButton {
                text: "Try launcher"
                primary: true
                onClicked: root.tryLauncher()
            }
            ActionButton {
                text: "Reset launcher settings"
                onClicked: root.resetLauncher()
            }
        }

        SectionHeader {
            text: "Look"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Wallpaper mode follows the active palette. Geometry follows the desktop when linked."
        }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    {
                        id: "desktop",
                        name: "Match desktop"
                    },
                    {
                        id: "compact",
                        name: "Compact"
                    },
                    {
                        id: "comfortable",
                        name: "Comfortable"
                    },
                    {
                        id: "spotlight",
                        name: "Spotlight"
                    },
                    {
                        id: "minimal",
                        name: "Minimal"
                    },
                    {
                        id: "wide",
                        name: "Wide list"
                    }
                ]
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.name
                    primary: root.draft.launcher_style === modelData.id
                    onClicked: root.editor.settings.patch({
                        launcher_style: modelData.id,
                        launcher_custom_size: false
                    })
                }
            }
        }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: [
                    {
                        id: "wallpaper",
                        name: "Wallpaper palette"
                    },
                    {
                        id: "glass",
                        name: "Translucent"
                    },
                    {
                        id: "contrast",
                        name: "High contrast"
                    },
                    {
                        id: "light",
                        name: "Light"
                    },
                    {
                        id: "monochrome",
                        name: "Monochrome"
                    }
                ]
                delegate: ActionButton {
                    required property var modelData
                    text: modelData.name
                    primary: root.draft.launcher_theme === modelData.id
                    onClicked: root.editor.setValue("launcher_theme", modelData.id)
                }
            }
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "The runner keeps a fixed top position. More results extend the bottom of the card instead of moving the whole window."
        }
        Choice {
            width: 300
            value: root.draft.launcher_position
            choices: [
                {
                    label: "Auto · respect the bar",
                    value: "auto"
                },
                {
                    label: "Fixed upper centre",
                    value: "center"
                },
                {
                    label: "Fixed near top edge",
                    value: "top"
                }
            ]
            onChosen: value => root.editor.setValue("launcher_position", value)
        }
        Choice {
            width: 300
            value: root.draft.launcher_font
            choices: [
                {
                    label: "Desktop interface font",
                    value: "interface"
                },
                {
                    label: "Desktop monospace font",
                    value: "mono"
                }
            ]
            onChosen: value => root.editor.setValue("launcher_font", value)
        }
        SettingToggle {
            width: parent.width
            label: "Match window corners and border thickness"
            value: root.draft.launcher_link_geometry
            onChanged: value => root.editor.setValue("launcher_link_geometry", value)
        }
        SettingToggle {
            width: parent.width
            label: "Show application icons"
            value: root.draft.launcher_icons
            onChanged: value => root.editor.setValue("launcher_icons", value)
        }
        SettingToggle {
            width: parent.width
            label: "Show result count"
            value: root.draft.launcher_counter
            onChanged: value => root.editor.setValue("launcher_counter", value)
        }
        SettingToggle {
            width: parent.width
            label: "Show keyboard hints"
            value: root.draft.launcher_show_hints
            onChanged: value => root.editor.setValue("launcher_show_hints", value)
        }
        SettingSlider {
            width: parent.width
            label: "Card opacity"
            from: 0.55
            to: 1
            step: 0.01
            percent: true
            value: root.draft.launcher_opacity
            onChanged: value => root.editor.setValue("launcher_opacity", value)
        }
        SettingToggle {
            width: parent.width
            label: "Use custom list dimensions"
            value: root.draft.launcher_custom_size
            onChanged: value => root.editor.setValue("launcher_custom_size", value)
        }
        SettingSlider {
            visible: root.draft.launcher_custom_size
            width: parent.width
            label: "Width in text columns"
            from: 20
            to: 90
            value: root.draft.launcher_width
            onChanged: value => root.editor.setValue("launcher_width", value)
        }
        SettingSlider {
            visible: root.draft.launcher_custom_size
            width: parent.width
            label: "Visible results"
            from: 4
            to: 20
            value: root.draft.launcher_rows
            onChanged: value => root.editor.setValue("launcher_rows", value)
        }

        SectionHeader {
            text: "Search"
        }
        SettingSlider {
            width: parent.width
            label: "Results in federated search"
            from: 4
            to: 30
            value: root.draft.launcher_max_results
            onChanged: value => root.editor.setValue("launcher_max_results", value)
        }
        SettingSlider {
            width: parent.width
            label: "Maximum file results"
            from: 8
            to: 60
            value: root.draft.launcher_max_files
            onChanged: value => root.editor.setValue("launcher_max_files", value)
        }
        Choice {
            width: 300
            value: root.draft.launcher_scope
            choices: [
                {
                    label: "Start with all · apps first",
                    value: "all"
                },
                {
                    label: "Start with apps only",
                    value: "apps"
                }
            ]
            onChosen: value => root.editor.setValue("launcher_scope", value)
        }
        Choice {
            width: 300
            value: root.draft.launcher_web_engine
            choices: [
                {
                    label: "Web: DuckDuckGo",
                    value: "ddg"
                },
                {
                    label: "Web: Google",
                    value: "g"
                },
                {
                    label: "Web: YouTube",
                    value: "yt"
                },
                {
                    label: "Web: GitHub",
                    value: "gh"
                },
                {
                    label: "Web: Wikipedia",
                    value: "w"
                },
                {
                    label: "Web: npm",
                    value: "npm"
                },
                {
                    label: "Web: OpenStreetMap",
                    value: "maps"
                }
            ]
            onChosen: value => root.editor.setValue("launcher_web_engine", value)
        }
        SettingToggle {
            width: parent.width
            label: "Show recent files in federated search"
            value: root.draft.launcher_show_recent_files
            onChanged: value => root.editor.setValue("launcher_show_recent_files", value)
        }
        SettingToggle {
            width: parent.width
            label: "Prewarm the runner after login"
            value: root.draft.launcher_prewarm
            onChanged: value => root.editor.setValue("launcher_prewarm", value)
        }
        SettingToggle {
            width: parent.width
            label: "Ask again before running a shell command"
            value: root.draft.launcher_command_confirm
            onChanged: value => root.editor.setValue("launcher_command_confirm", value)
        }
        SettingSlider {
            width: parent.width
            label: "Usage history entries"
            from: 10
            to: 500
            step: 10
            value: root.draft.launcher_history_limit
            onChanged: value => root.editor.setValue("launcher_history_limit", value)
        }
        ActionButton {
            text: "Clear usage history"
            onClicked: root.clearHistory()
        }
        Choice {
            width: 300
            value: root.draft.launcher_backend
            choices: [
                {
                    label: "Native runner",
                    value: "native"
                },
                {
                    label: "Fuzzel fallback",
                    value: "fuzzel"
                }
            ]
            onChosen: value => root.editor.setValue("launcher_backend", value)
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "The native runner is the fast path. Choosing fuzzel keeps the generated desktop-matched fuzzel fallback, for comparison or recovery."
        }

        SectionHeader {
            text: "Providers"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Disable a provider to remove it from federated search and its prefix. Commands and clipboard remain opt-in even when enabled."
        }
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: root.providers
                delegate: ActionButton {
                    required property var modelData
                    text: (root.draft.launcher_providers && root.draft.launcher_providers[modelData.id] !== false ? "✓ " : "○ ") + modelData.label
                    primary: !!(root.draft.launcher_providers && root.draft.launcher_providers[modelData.id] !== false)
                    onClicked: root.setProvider(modelData.id, !(root.draft.launcher_providers && root.draft.launcher_providers[modelData.id] !== false))
                }
            }
        }

        SectionHeader {
            text: "Hidden and pinned apps"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Pinned apps sort first in search and the empty state. Hidden apps disappear from the runner entirely."
        }
        Field {
            id: appSearch
            width: parent.width
            placeholderText: "Search installed applications"
        }
        ListView {
            width: parent.width
            height: 260
            clip: true
            model: root.filteredApps
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 34
                radius: 5
                color: appHover.hovered ? Theme.hover : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: controls.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    color: root.isHidden(modelData.id) ? Theme.faint : Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCompact
                    elide: Text.ElideRight
                }

                Row {
                    id: controls
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    ActionButton {
                        text: root.isPinned(modelData.id) ? "Unpin" : "Pin"
                        primary: root.isPinned(modelData.id)
                        onClicked: root.toggleList("launcher_pinned_apps", modelData.id)
                    }
                    ActionButton {
                        text: root.isHidden(modelData.id) ? "Show" : "Hide"
                        danger: root.isHidden(modelData.id)
                        onClicked: root.toggleList("launcher_hidden_apps", modelData.id)
                    }
                }

                HoverHandler {
                    id: appHover
                }
            }
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Changes are saved to look.json through rice-stage. The runner updates live; use Try launcher to preview."
        }
    }
}
