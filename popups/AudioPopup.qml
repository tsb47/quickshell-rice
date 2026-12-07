import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import ".."

Card {
    id: root
    property var sink
    property var source
    property var ui
    property var settings: null
    AudioPolicy {
        id: routingPolicy
    }
    property var routes: ({
            cards: [],
            streams: [],
            sinks: []
        })
    property string routeMessage: ""
    readonly property string audioHelper: Quickshell.env("RICE_AUDIO_HELPER") || Paths.helper("rice-audio")
    Process {
        id: routeList
        running: Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        command: ["python3", root.audioHelper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (value.cards)
                        root.routes = value;
                    else
                        root.routeMessage = value.message;
                } catch (e) {}
            }
        }
    }
    Timer {
        interval: 4000
        repeat: true
        running: Quickshell.env("RICE_STAGE_PREVIEW") !== "1"
        onTriggered: if (!routeList.running && !routeAction.running)
            routeList.running = true
    }
    Process {
        id: routeAction
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.routeMessage = JSON.parse(text).message;
                } catch (e) {
                    root.routeMessage = "Could not update audio routing";
                }
            }
        }
        onExited: routeList.running = true
    }
    function route(action, id, value) {
        if (routeAction.running)
            return;
        routeAction.command = ["python3", audioHelper, action, String(id), String(value)];
        routeAction.running = true;
    }
    readonly property var streams: (Pipewire.nodes ? Pipewire.nodes.values : []).filter(n => n.isStream && n.audio && !/^(bluez_|loopback-)/.test(n.name) && !String((n.properties || {})["media.class"] || "").endsWith("/Internal"))
    PwObjectTracker {
        objects: root.devices(false).concat(root.devices(true), root.streams)
    }
    implicitHeight: body.implicitHeight + pad * 2
    function devices(input) {
        return (Pipewire.nodes ? Pipewire.nodes.values : []).filter(n => n && !n.isStream && n.audio && (input ? !n.isSink : n.isSink));
    }
    function label(node, input) {
        if (!node)
            return input ? "No microphone available" : "No output available";
        const p = node.properties || ({});
        const name = p["node.description"] || p["node.nick"] || node.name || "Audio device";
        return name.indexOf("Built-in Audio") === 0 ? (input ? "Built-in microphone" : "Built-in audio") : name;
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: root.pad
        clip: true
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        Column {
            id: body
            width: parent.width
            spacing: 12
            DialogHeader {
                width: parent.width
                symbol: "audio"
                title: "Sound"
                meta: root.label(root.sink, false)
            }
            SettingToggle {
                visible: !!root.settings
                width: parent.width
                label: "Automatically use connected headphones"
                value: root.settings ? root.settings.data.audio_auto_headphones : true
                onChanged: value => root.settings.change("audio_auto_headphones", value)
            }
            SectionLabel {
                visible: !!root.settings
                width: parent.width
                wrapMode: Text.WordWrap
                text: routingPolicy.status.message || ""
                color: routingPolicy.status.state === "error" ? Theme.red : Theme.subtext
            }
            BodyText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Output and microphone are independent. A manual output choice stays in effect until a new headphone connection."
            }
            Repeater {
                model: [false, true]
                Column {
                    id: group
                    required property bool modelData
                    readonly property var node: modelData ? root.source : root.sink
                    width: body.width
                    spacing: 6
                    SectionHeader {
                        text: group.modelData ? "Microphone" : "Output volume"
                    }
                    Row {
                        width: parent.width
                        spacing: 8
                        ActionButton {
                            symbol: group.modelData ? "mic" : group.node && group.node.audio && group.node.audio.muted ? "muted" : "audio"
                            tooltip: group.node && group.node.audio && group.node.audio.muted ? "Unmute" : "Mute"
                            primary: !!(group.node && group.node.audio && group.node.audio.muted)
                            enabled: !!(group.node && group.node.audio)
                            onClicked: group.node.audio.muted = !group.node.audio.muted
                        }
                        HSlider {
                            width: parent.width - 110
                            label: group.modelData ? "Microphone level" : "Output volume"
                            enabled: !!(group.node && group.node.audio)
                            value: group.node && group.node.audio ? group.node.audio.volume : 0
                            onMoved: value => {
                                if (group.node && group.node.audio)
                                    group.node.audio.volume = value;
                            }
                        }
                        Text {
                            width: 48
                            height: 36
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignRight
                            text: group.node && group.node.audio ? Math.round(group.node.audio.volume * 100) + "%" : "—"
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCompact
                        }
                    }
                    Text {
                        visible: !group.node
                        text: root.label(null, group.modelData)
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeBody
                    }
                    Repeater {
                        model: root.devices(group.modelData)
                        MenuRow {
                            required property var modelData
                            width: group.width
                            text: root.label(modelData, group.modelData)
                            active: modelData === group.node
                            onClicked: {
                                if (group.modelData)
                                    Pipewire.preferredDefaultAudioSource = modelData;
                                else
                                    Pipewire.preferredDefaultAudioSink = modelData;
                            }
                        }
                    }
                }
            }
            BodyText {
                text: "Tip: scroll over the bar’s volume icon to adjust sound."
                width: parent.width
                wrapMode: Text.WordWrap
            }
            Divider {
                visible: root.streams.length > 0
            }
            SectionHeader {
                text: "Applications"
                visible: root.streams.length > 0
            }
            Repeater {
                model: root.streams
                Column {
                    required property var modelData
                    width: body.width
                    spacing: 4
                    SectionLabel {
                        text: parent.modelData.description || parent.modelData.name
                        width: parent.width
                        elide: Text.ElideRight
                    }
                    HSlider {
                        width: parent.width
                        label: "Application volume"
                        value: parent.modelData.audio.volume
                        onMoved: value => parent.modelData.audio.volume = value
                    }
                }
            }
            ActionButton {
                text: "Routing & device profiles…"
                onClicked: Quickshell.execDetached(["pavucontrol"])
            }
            Repeater {
                model: root.routes.streams
                Column {
                    required property var modelData
                    width: body.width
                    spacing: 4
                    SectionLabel {
                        text: parent.modelData.name + " output"
                    }
                    Choice {
                        width: parent.width
                        value: parent.modelData.sink
                        choices: root.routes.sinks.map(s => ({
                                    label: s.name,
                                    value: s.id
                                }))
                        enabled: !routeAction.running
                        onChosen: value => root.route("move", parent.modelData.id, value)
                    }
                }
            }
            Repeater {
                model: root.routes.cards
                Column {
                    required property var modelData
                    width: body.width
                    spacing: 4
                    SectionLabel {
                        text: parent.modelData.name + " · Music / calls profile"
                        width: parent.width
                        elide: Text.ElideRight
                    }
                    Choice {
                        width: parent.width
                        value: parent.modelData.active
                        choices: parent.modelData.profiles.map(p => ({
                                    label: p.name,
                                    value: p.id
                                }))
                        enabled: !routeAction.running
                        onChosen: value => root.route("profile", parent.modelData.id, value)
                    }
                }
            }
            SectionLabel {
                text: root.routeMessage
                width: parent.width
                wrapMode: Text.WordWrap
            }
        }
    }
}
