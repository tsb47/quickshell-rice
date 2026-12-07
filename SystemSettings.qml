import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import "popups"
import "SettingsIndex.js" as SettingsIndex
import "."

Item {
    id: root
    property var ui
    property var settings
    property var bar
    property var stats
    property string page: "appearance"
    property string search: ""
    readonly property var draft: settings.data
    signal closeRequested
    signal designRequested

    function setValue(key, value) {
        settings.change(key, value);
    }
    function revert() {
        settings.undo();
    }
    function apply() {
        settings.flush();
    }
    onPageChanged: ui.settingsPage = page

    RowLayout {
        anchors.fill: parent
        spacing: 20
        ColumnLayout {
            Layout.preferredWidth: 190
            Layout.minimumWidth: 190
            Layout.maximumWidth: 190
            Layout.fillHeight: true
            spacing: 8
            Field {
                Layout.fillWidth: true
                placeholderText: "Find settings…"
                Accessible.name: "Search settings"
                onTextChanged: root.search = text
            }
            ListView {
                id: navigation
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 5
                boundsBehavior: Flickable.StopAtBounds
                model: SettingsIndex.systemPages(root.search)
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                delegate: BarButton {
                    required property var modelData
                    required property int index
                    width: ListView.view.width - 10
                    implicitHeight: 38
                    text: modelData.label
                    tooltip: modelData.label
                    active: root.page === modelData.id
                    onActiveFocusChanged: if (activeFocus)
                        navigation.positionViewAtIndex(index, ListView.Contain)
                    onClicked: root.page = modelData.id
                }
            }
            ActionButton {
                Layout.fillWidth: true
                text: "Desktop design"
                symbol: "stage"
                onClicked: root.designRequested()
            }
        }
        Loader {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 220
            sourceComponent: root.pageComponents[root.page] || appearancePage
        }
    }
    readonly property var pageComponents: ({
            "appearance": appearancePage,
            "health": healthPage,
            "agenda": agendaPage,
            "notifications": notificationPage,
            "sound": soundPage,
            "dictation": dictationPage,
            "network": networkPage,
            "bluetooth": bluetoothPage,
            "power": powerPage,
            "display": displayPage,
            "about": aboutPage,
            "lock": lockPage,
            "agents": agentsPage,
            "terminal": terminalPage,
            "shortcuts": shortcutPage
        })
    Component {
        id: soundPage
        AudioPopup {
            sink: root.bar.sink
            source: root.bar.source
            ui: root.ui
            settings: root.settings
        }
    }
    Component {
        id: notificationPage
        NotificationPopup {
            ui: root.ui
        }
    }
    Component {
        id: dictationPage
        DictationPage {
            ui: root.ui
        }
    }
    Component {
        id: networkPage
        NetworkPopup {
            wifi: root.bar.wifi
            wired: root.bar.wired
            ui: root.ui
        }
    }
    Component {
        id: bluetoothPage
        BluetoothPopup {
            ui: root.ui
        }
    }
    Component {
        id: powerPage
        PowerPopup {
            ui: root.ui
            settings: root.settings
        }
    }
    Component {
        id: aboutPage
        SystemPopup {
            stats: root.stats
        }
    }
    Component {
        id: displayPage
        DisplaySettings {
            settings: root.settings
        }
    }
    Component {
        id: healthPage
        HealthPage {}
    }
    Component {
        id: agendaPage
        AgendaPage {
            ui: root.ui
        }
    }
    Component {
        id: appearancePage
        Column {
            spacing: 16
            PageTitle {
                text: "Desktop design"
            }
            SectionLabel {
                text: "Wallpaper, colours, windows, bar layout, widgets and animations live in the design tabs above."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            ActionButton {
                text: "Open desktop design"
                symbol: "stage"
                onClicked: root.designRequested()
            }
        }
    }
    Component {
        id: lockPage
        Column {
            spacing: 18
            PageTitle {
                text: "Lock & sleep"
            }
            SectionLabel {
                text: "Hyprlock · follows your desktop theme"
            }
            Choice {
                width: Math.min(360, parent.width)
                value: root.draft.lock_style || "quiet-glass"
                choices: [
                    {
                        label: "Quiet Glass",
                        value: "quiet-glass"
                    },
                    {
                        label: "Minimal",
                        value: "minimal"
                    }
                ]
                onChosen: value => root.setValue("lock_style", value)
            }
            SectionLabel {
                text: "Wallpaper, colours, fonts, corners and clock format follow Stage. The password field stays visible, with keyboard, Caps Lock and battery feedback."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            SectionLabel {
                text: "Automatic locking respects application idle inhibitors. Locking is also requested before sleep."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            SettingSlider {
                width: parent.width
                label: "Turn screen off after"
                value: root.draft.dpms_minutes
                from: 0
                to: 120
                unit: "min"
                onChanged: value => root.setValue("dpms_minutes", value)
            }
            SettingSlider {
                width: parent.width
                label: "Lock after inactivity"
                value: root.draft.lock_minutes
                from: 1
                to: 120
                unit: "min"
                onChanged: value => root.setValue("lock_minutes", value)
            }
            SettingSlider {
                width: parent.width
                label: "Sleep after inactivity"
                value: root.draft.suspend_minutes
                from: 0
                to: 240
                unit: "min"
                onChanged: value => root.setValue("suspend_minutes", value)
            }
            SectionLabel {
                text: "Defaults: screen off 5 min, lock 15 min, sleep 30 min. 0 means never. Closing the lid locks instead of sleeping; sleep starts only from inactivity."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            ActionButton {
                text: "Lock now"
                symbol: "lock"
                onClicked: Quickshell.execDetached([Paths.helper("rice-lock"), "lock"])
            }
        }
    }
    Component {
        id: agentsPage
        Column {
            spacing: 16
            PageTitle {
                text: "Agents"
            }
            SectionLabel {
                text: "OpenCode is the default coding agent. The bar icon appears once OpenCode has usage and hides again when there is none."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            Choice {
                width: parent.width
                value: root.draft.agent_default
                choices: [
                    {
                        label: "OpenCode",
                        value: "opencode"
                    }
                ]
                onChosen: value => root.setValue("agent_default", value)
            }
            SettingSlider {
                width: parent.width
                label: "Refresh usage every"
                value: root.draft.agent_refresh_minutes
                from: 5
                to: 60
                unit: "min"
                onChanged: value => root.setValue("agent_refresh_minutes", value)
            }
            Field {
                width: parent.width
                text: root.draft.agent_workdir || "$HOME"
                placeholderText: "Working directory"
                onEditingFinished: root.setValue("agent_workdir", text.trim() === "" ? "$HOME" : text.trim())
            }
            SettingToggle {
                width: parent.width
                label: "Show local Ollama models"
                value: root.draft.agent_show_local_models
                onChanged: value => root.setValue("agent_show_local_models", value)
            }
            Choice {
                width: parent.width
                visible: root.draft.agent_show_local_models
                value: root.draft.agent_local_model
                choices: AgentState.localModels.length ? AgentState.localModels.map(m => ({
                            label: m.name,
                            value: m.name
                        })) : [
                    {
                        label: "No local models",
                        value: ""
                    }
                ]
                onChosen: value => root.setValue("agent_local_model", value)
            }
            SectionLabel {
                width: parent.width
                wrapMode: Text.WordWrap
                text: AgentState.goRequired ? ("Provider limits: " + AgentState.limitsStatus + ". Local usage is still shown.") : (AgentState.limits.length ? "Provider limits: live from OpenCode Go." : "Provider limits: not available.")
            }
            SectionLabel {
                width: parent.width
                wrapMode: Text.WordWrap
                text: AgentState.crashes.length > 0 ? ("Crash watcher: " + AgentState.crashes.length + " recent crash(es) available in the Agents panel.") : "Crash watcher: no recent crashes."
            }
            SectionLabel {
                visible: AgentState.providers.length > 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Providers: " + AgentState.providers.map(p => p.name + (p.balance && p.balance.total ? " (" + p.balance.currency + " " + p.balance.total + ")" : "")).join(" · ")
            }
            Row {
                spacing: 8
                ActionButton {
                    text: "Refresh usage"
                    symbol: "restart"
                    onClicked: AgentState.refreshUsage(true)
                }
                ActionButton {
                    text: "Open instructions"
                    symbol: "note"
                    onClicked: AgentState.openInstructions()
                }
            }
            SectionLabel {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Left-click the bar icon for usage, models and crashes. Right-click launches OpenCode; middle-click refreshes."
            }
        }
    }
    Component {
        id: terminalPage
        Flickable {
            clip: true
            contentHeight: terminalBody.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar {
                active: true
            }
            Column {
                id: terminalBody
                width: parent.width - 14
                spacing: 16
                PageTitle {
                    text: "Terminal"
                }
                SectionLabel {
                    text: "Super+` toggles one persistent drop-down terminal. Hiding it keeps the shell and jobs running."
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
                Choice {
                    value: root.draft.dropdown_edge
                    choices: [
                        {
                            label: "Drop from top",
                            value: "top"
                        },
                        {
                            label: "Rise from bottom",
                            value: "bottom"
                        }
                    ]
                    onChosen: value => root.setValue("dropdown_edge", value)
                }
                SettingSlider {
                    width: parent.width
                    label: "Drop-down width"
                    value: root.draft.dropdown_width
                    from: 40
                    to: 100
                    unit: "%"
                    onChanged: value => root.setValue("dropdown_width", value)
                }
                SettingSlider {
                    width: parent.width
                    label: "Drop-down height"
                    value: root.draft.dropdown_height
                    from: 25
                    to: 90
                    unit: "%"
                    onChanged: value => root.setValue("dropdown_height", value)
                }
                SettingSlider {
                    width: parent.width
                    label: "Drop-down opacity"
                    value: root.draft.dropdown_opacity
                    from: .5
                    to: 1
                    step: .01
                    percent: true
                    onChanged: value => root.setValue("dropdown_opacity", value)
                }
                SectionLabel {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Opacity updates live for terminals opened after this upgrade. An older persistent terminal needs a normal close/reopen once."
                }
                SettingToggle {
                    width: parent.width
                    label: "Show system summary in new terminal shells"
                    value: root.draft.fetch_enabled
                    onChanged: value => root.setValue("fetch_enabled", value)
                }
                SettingToggle {
                    width: parent.width
                    label: "Compact startup summary"
                    value: root.draft.fetch_compact
                    onChanged: value => root.setValue("fetch_compact", value)
                }
                SectionLabel {
                    text: "Fastfetch uses an ASCII logo and local system statistics. Package and font scans are excluded."
                    width: parent.width
                    wrapMode: Text.WordWrap
                }
                ActionButton {
                    text: "Toggle drop-down terminal"
                    symbol: "terminal"
                    onClicked: {
                        root.closeRequested();
                        Quickshell.execDetached(["/usr/bin/python3", Quickshell.env("RICE_DROPDOWN_HELPER") || Paths.helper("rice-dropdown")]);
                    }
                }
            }
        }
    }
    Component {
        id: shortcutPage
        Column {
            spacing: 18
            PageTitle {
                text: "Keyboard shortcuts"
            }
            SectionLabel {
                text: "Super+K or Super+/ opens searchable help for the desktop, workspaces, Stage, Kitty and tmux."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            ActionButton {
                text: "Open shortcut help"
                symbol: "help"
                onClicked: root.ui.toggleHelp()
            }
        }
    }
}
