import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import ".."

Card {
    id: root
    property var ui
    property var settings

    readonly property var modelRows: (AgentState.usage.models || []).slice(0, 4)
    readonly property var crashRows: AgentState.crashes.slice(-3).reverse()
    readonly property bool showLocal: AgentState.config.agent_show_local_models !== false && AgentState.localModels.length > 0

    implicitHeight: flick.height + pad * 2
    Component.onCompleted: {
        AgentState.refreshUsage(false);
        AgentState.refreshModels(false);
        AgentState.refreshCrashes();
    }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theme.panel
        z: -1
    }

    function providerDetail(row) {
        const balance = row.balance || ({});
        if (balance.total)
            return String(balance.currency || "") + " " + String(balance.total) + " balance";
        return String(row.status || "Local usage");
    }

    function resetText(limit) {
        const seconds = Number(limit.resetInSec || 0);
        if (seconds > 0) {
            const hours = Math.floor(seconds / 3600);
            const minutes = Math.round((seconds % 3600) / 60);
            return hours > 0 ? "resets in " + hours + "h " + minutes + "m" : "resets in " + minutes + "m";
        }
        return limit.resetsAt ? "resets " + String(limit.resetsAt).replace("T", " ").slice(0, 16) : "";
    }

    Flickable {
        id: flick
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        height: body.implicitHeight
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}

        Column {
            id: body
            width: flick.width
            spacing: 10

            DialogHeader {
                width: parent.width
                symbol: "agent"
                title: "Agents"
                meta: AgentState.defaultAgent + (AgentState.goRequired ? " · local usage" : " · OpenCode Go")
                detail: AgentState.limitsStale ? "stale" : ""
            }

            Row {
                width: parent.width
                spacing: 8
                Repeater {
                    model: [
                        {
                            label: "Today",
                            data: AgentState.today
                        },
                        {
                            label: "7 days",
                            data: AgentState.week
                        },
                        {
                            label: "All time",
                            data: AgentState.allTime
                        }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        width: (body.width - 16) / 3
                        height: 64
                        radius: Theme.smallRadius
                        color: Theme.control
                        border.width: 1
                        border.color: Theme.hairline
                        Column {
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 2
                            SectionLabel {
                                text: modelData.label
                            }
                            Text {
                                text: AgentState.money(modelData.data.cost)
                                color: Theme.text
                                font.family: Theme.mono
                                font.pixelSize: Theme.typeSubtitle
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: AgentState.tokens(modelData.data.tokens ? modelData.data.tokens.total : 0) + " tokens · " + String(modelData.data.sessions || 0) + " sessions"
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCaption
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }
                    }
                }
            }

            Field {
                id: promptField
                width: parent.width
                placeholderText: "Ask OpenCode…"
                onAccepted: {
                    AgentState.prompt(text);
                    text = "";
                }
            }

            Flow {
                width: parent.width
                spacing: 6
                ActionButton {
                    text: "New session"
                    symbol: "agent"
                    primary: true
                    onClicked: AgentState.launch()
                }
                ActionButton {
                    text: "Refresh"
                    symbol: "restart"
                    onClicked: AgentState.refreshUsage(true)
                }
                ActionButton {
                    text: "Instructions"
                    symbol: "note"
                    onClicked: AgentState.openInstructions()
                }
                ActionButton {
                    text: "Settings"
                    symbol: "settings"
                    onClicked: root.ui.settingsTo("agents")
                }
            }

            Column {
                visible: root.crashRows.length > 0
                width: parent.width
                spacing: 2
                SectionHeader {
                    text: "Recent crashes"
                }
                Repeater {
                    model: root.crashRows
                    delegate: MenuRow {
                        required property var modelData
                        width: parent.width
                        text: modelData.comm || ("pid " + modelData.pid)
                        subtext: (modelData.signal || "crash") + " · " + String(modelData.time || "")
                        trailing: "Diagnose"
                        onClicked: AgentState.diagnose(modelData.pid)
                    }
                }
            }

            Column {
                visible: AgentState.providers.length > 0
                width: parent.width
                spacing: 5
                SectionHeader {
                    text: "Providers"
                }
                Repeater {
                    model: AgentState.providers
                    delegate: Column {
                        required property var modelData
                        width: parent.width
                        spacing: 1
                        Row {
                            width: parent.width
                            Text {
                                text: modelData.name
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCompact
                                width: Math.max(80, parent.width - detail.width - 10)
                                elide: Text.ElideRight
                            }
                            Text {
                                id: detail
                                text: root.providerDetail(modelData)
                                color: modelData.balance && modelData.balance.available ? Theme.accent : Theme.faint
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCaption
                                elide: Text.ElideRight
                            }
                        }
                        Text {
                            width: parent.width
                            text: "local " + AgentState.money(modelData.cost) + " · " + AgentState.tokens(modelData.tokens ? modelData.tokens.total : 0) + " tokens · " + String(modelData.sessions || 0) + " sessions"
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCaption
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 6
                SectionHeader {
                    text: "Provider limits"
                }
                Repeater {
                    model: AgentState.limits
                    delegate: Column {
                        required property var modelData
                        width: parent.width
                        spacing: 2
                        Row {
                            width: parent.width
                            Text {
                                text: modelData.label
                                color: Theme.text
                                font.family: Theme.font
                                font.pixelSize: Theme.typeSmall
                                width: parent.width - pct.width - reset.width - 16
                                elide: Text.ElideRight
                            }
                            Text {
                                id: pct
                                text: AgentState.percent(modelData.percent)
                                color: Theme.accent
                                font.family: Theme.mono
                                font.pixelSize: Theme.typeSmall
                            }
                            Text {
                                id: reset
                                text: root.resetText(modelData)
                                color: Theme.faint
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCaption
                            }
                        }
                        Rectangle {
                            width: parent.width
                            height: 5
                            radius: 3
                            color: Theme.controlActive
                            Rectangle {
                                width: Math.max(0, parent.width * Number(modelData.percent || 0))
                                height: parent.height
                                radius: 3
                                color: Number(modelData.percent || 0) >= 0.9 ? Theme.red : Theme.accent
                            }
                        }
                    }
                }
                Rectangle {
                    visible: AgentState.goRequired
                    width: parent.width
                    height: goText.implicitHeight + 16
                    radius: Theme.smallRadius
                    color: Theme.accentFill(0.08)
                    border.width: 1
                    border.color: Theme.hairline
                    SectionLabel {
                        id: goText
                        anchors.fill: parent
                        anchors.margins: 8
                        wrapMode: Text.WordWrap
                        text: AgentState.goRequired ? "Provider limits need OpenCode Go. Local usage is still shown." : (AgentState.limitsStatus || AgentState.authHelp || "Provider limits unavailable")
                    }
                }
            }

            Column {
                visible: root.modelRows.length > 0
                width: parent.width
                spacing: 3
                SectionHeader {
                    text: "Models · all time"
                }
                Repeater {
                    model: root.modelRows
                    delegate: Row {
                        required property var modelData
                        width: parent.width
                        spacing: 8
                        Text {
                            text: modelData.model
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeSmall
                            width: parent.width - cost.width - 12
                            elide: Text.ElideRight
                        }
                        Text {
                            id: cost
                            text: AgentState.money(modelData.cost) + " · " + AgentState.tokens(modelData.tokens ? modelData.tokens.total : 0)
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCaption
                        }
                    }
                }
            }

            Column {
                visible: root.showLocal
                width: parent.width
                spacing: 2
                SectionHeader {
                    text: "Local models"
                }
                Repeater {
                    model: AgentState.localModels
                    delegate: MenuRow {
                        required property var modelData
                        width: parent.width
                        text: modelData.name
                        subtext: "Launch OpenCode on this model"
                        trailing: "run"
                        onClicked: AgentState.launchLocal(modelData.name)
                    }
                }
            }

            SectionLabel {
                visible: !AgentState.hasUsage
                width: parent.width
                wrapMode: Text.WordWrap
                text: "No OpenCode usage yet. Start a session above and the bar icon will appear after the next refresh."
            }
        }
    }
}
