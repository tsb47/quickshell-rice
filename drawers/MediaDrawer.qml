import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import ".."

// Bottom sheet: a full now-playing surface with artwork, seek, transport,
// player switching and the system output level, all without leaving the
// desktop. The content is capped and centred so a wide monitor does not turn
// the middle column into an empty runway.
Item {
    id: root

    property var ui
    property var settings
    property var player: null
    property var sink: Pipewire.defaultAudioSink
    property var selectedPlayer: null

    readonly property var players: {
        const list = Mpris.players && Mpris.players.values ? Mpris.players.values : [];
        return list.slice ? list.slice() : list;
    }
    readonly property var currentPlayer: {
        if (selectedPlayer && players.indexOf(selectedPlayer) >= 0)
            return selectedPlayer;
        return player;
    }
    readonly property bool hasPlayer: !!currentPlayer
    readonly property bool drawerActive: !!ui && ui.drawer === "media"
    readonly property bool playing: hasPlayer && currentPlayer.playbackState === MprisPlaybackState.Playing
    readonly property bool paused: hasPlayer && currentPlayer.playbackState === MprisPlaybackState.Paused
    readonly property real length: hasPlayer && currentPlayer.length > 0 ? currentPlayer.length : 0
    readonly property bool canSeek: hasPlayer && !!currentPlayer.canSeek && length > 0
    readonly property bool canToggle: hasPlayer && !!currentPlayer.canTogglePlaying
    readonly property int volume: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property var outputs: Pipewire.nodes ? Pipewire.nodes.values.filter(n => n && !n.isStream && n.isSink && n.audio) : []
    readonly property var outputChoices: {
        const list = outputs.map(n => ({
                    label: n.description || n.name || "Audio output",
                    value: n
                }));
        return list.length > 0 ? list : [
            {
                label: "No audio output",
                value: null
            }
        ];
    }
    readonly property string stateLabel: !hasPlayer ? "IDLE" : playing ? "PLAYING" : paused ? "PAUSED" : "STOPPED"
    readonly property color stateTint: playing ? Theme.green : paused ? Theme.yellow : Theme.faint

    property int tick: 0
    property bool showRemaining: false

    readonly property real position: {
        tick;
        return hasPlayer && currentPlayer.position > 0 ? currentPlayer.position : 0;
    }

    function clock(seconds) {
        if (!isFinite(seconds) || seconds <= 0)
            return "0:00";
        const total = Math.floor(seconds);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total % 3600 / 60);
        const s = total % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : String(m)) + ":" + String(s).padStart(2, "0");
    }

    onPlayersChanged: {
        if (selectedPlayer && players.indexOf(selectedPlayer) < 0)
            selectedPlayer = null;
    }
    onDrawerActiveChanged: if (!drawerActive)
        showRemaining = false

    Timer {
        interval: 500
        repeat: true
        running: root.drawerActive && root.playing
        onTriggered: root.tick++
    }

    Shortcut {
        sequence: "Space"
        enabled: root.drawerActive
        onActivated: if (root.canToggle)
            root.currentPlayer.togglePlaying()
    }
    Shortcut {
        sequence: "Ctrl+Left"
        enabled: root.drawerActive && root.canSeek
        onActivated: root.currentPlayer.seek(-10)
    }
    Shortcut {
        sequence: "Ctrl+Right"
        enabled: root.drawerActive && root.canSeek
        onActivated: root.currentPlayer.seek(10)
    }
    Shortcut {
        sequence: "Shift+Left"
        enabled: root.drawerActive && root.hasPlayer && root.currentPlayer.canGoPrevious
        onActivated: root.currentPlayer.previous()
    }
    Shortcut {
        sequence: "Shift+Right"
        enabled: root.drawerActive && root.hasPlayer && root.currentPlayer.canGoNext
        onActivated: root.currentPlayer.next()
    }

    PwObjectTracker {
        objects: root.outputs
    }

    Item {
        anchors.fill: parent
        anchors.margins: 20
        anchors.leftMargin: 22

        RowLayout {
            id: row
            width: Math.min(parent.width, 1040)
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 20

            // Album sleeve ----------------------------------------------------
            Rectangle {
                id: sleeve
                Layout.preferredWidth: row.height
                Layout.fillHeight: true
                radius: 14
                clip: true
                color: Theme.accentFill(0.10)
                border.width: 1
                border.color: Theme.accentFill(0.24)

                Icon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    name: "media"
                    width: 46
                    height: 46
                    color: Theme.accent
                }
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.hasPlayer && root.currentPlayer.trackArtUrl ? root.currentPlayer.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Motion.duration(220)
                            easing.type: Easing.OutCubic
                        }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    visible: art.status === Image.Ready
                    gradient: Gradient {
                        GradientStop {
                            position: 0
                            color: "transparent"
                        }
                        GradientStop {
                            position: 1
                            color: Qt.rgba(0, 0, 0, 0.38)
                        }
                    }
                }
                Visualizer {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.bottomMargin: 16
                    height: 34
                    bars: 28
                    active: root.drawerActive && root.hasPlayer && root.playing
                    visible: active
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 3
                    color: Theme.accent
                    visible: root.hasPlayer
                    Rectangle {
                        width: parent.width * (root.length > 0 ? Math.max(0, Math.min(1, root.position / root.length)) : 0)
                        height: parent.height
                        color: Theme.highlight
                    }
                }
            }

            // Track, seek and transport --------------------------------------
            Column {
                id: info
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 5

                DrawerHeader {
                    width: parent.width
                    label: "NOW PLAYING"
                    ui: root.ui
                }

                Row {
                    width: parent.width
                    spacing: 7

                    Text {
                        width: Math.max(0, parent.width - (openPlayer.visible ? openPlayer.width + 8 : 0))
                        text: root.hasPlayer ? (root.currentPlayer.trackTitle || "Unknown title") : "Nothing playing"
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: root.hasPlayer ? 22 : 18
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    ActionButton {
                        id: openPlayer
                        visible: root.hasPlayer && !!root.currentPlayer.canRaise
                        implicitWidth: 30
                        implicitHeight: 24
                        symbol: "external"
                        tooltip: "Open player window"
                        onClicked: if (root.hasPlayer)
                            root.currentPlayer.raise()
                    }
                }

                Row {
                    width: parent.width
                    spacing: 8

                    Rectangle {
                        id: statePill
                        height: 18
                        width: stateRow.implicitWidth + 18
                        radius: 9
                        color: Theme.accentFill(root.playing ? 0.12 : 0.06)
                        anchors.verticalCenter: parent.verticalCenter
                        Row {
                            id: stateRow
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                width: 5
                                height: 5
                                radius: 3
                                color: root.stateTint
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: root.stateLabel
                                color: root.stateTint
                                font.family: Theme.font
                                font.pixelSize: Theme.typeNano
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.7
                            }
                        }
                    }
                    Text {
                        width: Math.max(0, parent.width - statePill.width - identity.width - 16)
                        text: root.hasPlayer ? (root.currentPlayer.trackArtist || "Unknown artist") : "Start a track in any media player and it will appear here."
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pixelSize: Theme.typeCompact
                        elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        id: identity
                        width: Math.min(150, implicitWidth)
                        text: root.hasPlayer ? (root.currentPlayer.identity || "") : ""
                        color: Theme.faint
                        font.family: Theme.font
                        font.pixelSize: Theme.typeCaption
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignRight
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Text {
                    width: parent.width
                    visible: root.hasPlayer && !!root.currentPlayer.trackAlbum
                    text: root.hasPlayer ? (root.currentPlayer.trackAlbum || "") : ""
                    color: Theme.faint
                    font.family: Theme.font
                    font.pixelSize: Theme.typeSmall
                    elide: Text.ElideRight
                }

                // Empty state -------------------------------------------------
                Row {
                    visible: !root.hasPlayer
                    spacing: 7
                    ActionButton {
                        text: "Open launcher"
                        symbol: "search"
                        onClicked: root.ui.openLauncher("")
                    }
                    ActionButton {
                        text: "Sound settings"
                        symbol: "audio"
                        onClicked: root.ui.openSystem("sound")
                    }
                }

                // Seek --------------------------------------------------------
                Column {
                    visible: root.hasPlayer
                    width: parent.width
                    spacing: 2
                    HSlider {
                        width: parent.width
                        from: 0
                        to: 1
                        stepSize: 0.001
                        enabled: root.canSeek
                        value: root.length > 0 ? Math.max(0, Math.min(1, root.position / root.length)) : 0
                        label: "Seek"
                        onMoved: value => {
                            if (root.canSeek) {
                                root.currentPlayer.position = value * root.length;
                                root.tick++;
                            }
                        }
                    }
                    Row {
                        width: parent.width
                        Text {
                            text: root.clock(root.position)
                            color: Theme.faint
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCaption
                        }
                        Item {
                            width: parent.width - 92
                            height: 1
                        }
                        Text {
                            text: root.showRemaining ? "-" + root.clock(Math.max(0, root.length - root.position)) : root.clock(root.length)
                            color: Theme.faint
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeCaption
                            TapHandler {
                                onTapped: root.showRemaining = !root.showRemaining
                            }
                        }
                    }
                }

                // Transport ---------------------------------------------------
                Row {
                    visible: root.hasPlayer
                    spacing: 6
                    ActionButton {
                        visible: root.hasPlayer && !!root.currentPlayer.shuffleSupported
                        symbol: "shuffle"
                        primary: root.hasPlayer && root.currentPlayer.shuffle
                        tooltip: root.hasPlayer && root.currentPlayer.shuffle ? "Shuffle on" : "Shuffle off"
                        onClicked: if (root.hasPlayer)
                            root.currentPlayer.shuffle = !root.currentPlayer.shuffle
                    }
                    ActionButton {
                        symbol: "left"
                        tooltip: "Previous track"
                        enabled: root.hasPlayer && root.currentPlayer.canGoPrevious
                        onClicked: root.currentPlayer.previous()
                    }
                    ActionButton {
                        symbol: root.playing ? "pause" : "play"
                        text: root.playing ? "Pause" : "Play"
                        primary: true
                        enabled: root.canToggle
                        onClicked: root.currentPlayer.togglePlaying()
                    }
                    ActionButton {
                        symbol: "right"
                        tooltip: "Next track"
                        enabled: root.hasPlayer && root.currentPlayer.canGoNext
                        onClicked: root.currentPlayer.next()
                    }
                    ActionButton {
                        visible: root.hasPlayer && !!root.currentPlayer.loopSupported
                        symbol: root.hasPlayer && root.currentPlayer.loopState === MprisLoopState.Track ? "repeat-one" : "repeat"
                        primary: root.hasPlayer && root.currentPlayer.loopState !== MprisLoopState.None
                        tooltip: !root.hasPlayer || root.currentPlayer.loopState === MprisLoopState.None ? "Repeat off" : root.currentPlayer.loopState === MprisLoopState.Track ? "Repeat track" : "Repeat playlist"
                        onClicked: {
                            if (!root.hasPlayer)
                                return;
                            root.currentPlayer.loopState = root.currentPlayer.loopState === MprisLoopState.None ? MprisLoopState.Playlist : root.currentPlayer.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None;
                        }
                    }
                    ActionButton {
                        text: "−10s"
                        enabled: root.canSeek
                        onClicked: root.currentPlayer.seek(-10)
                    }
                    ActionButton {
                        text: "+10s"
                        enabled: root.canSeek
                        onClicked: root.currentPlayer.seek(10)
                    }
                }

                // Player switcher --------------------------------------------
                Flow {
                    width: parent.width
                    spacing: 6
                    visible: root.players.length > 1
                    Repeater {
                        model: root.players
                        ActionButton {
                            required property var modelData
                            text: modelData.identity || "Player"
                            primary: modelData === root.currentPlayer
                            onClicked: root.selectedPlayer = modelData
                        }
                    }
                }
            }

            // System output level ---------------------------------------------
            Column {
                id: output
                Layout.preferredWidth: 200
                Layout.alignment: Qt.AlignVCenter
                spacing: 6

                Row {
                    width: parent.width
                    spacing: 6
                    SectionHeader {
                        width: parent.width - 38
                        text: "Output"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    ActionButton {
                        symbol: root.muted ? "muted" : "audio"
                        tooltip: root.muted ? "Unmute" : "Mute"
                        primary: root.muted
                        enabled: !!root.sink && !!root.sink.audio
                        onClicked: if (root.sink && root.sink.audio)
                            root.sink.audio.muted = !root.sink.audio.muted
                    }
                }
                HSlider {
                    width: parent.width
                    value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                    label: "Output volume"
                    enabled: !!root.sink && !!root.sink.audio
                    onMoved: value => {
                        if (root.sink && root.sink.audio)
                            root.sink.audio.volume = value;
                    }
                }
                Text {
                    width: parent.width
                    text: root.muted ? root.volume + "% · muted" : root.volume + "%"
                    color: root.muted ? Theme.yellow : Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeSmall
                }
                SectionLabel {
                    text: "OUTPUT DEVICE"
                }
                Choice {
                    width: parent.width
                    choices: root.outputChoices
                    value: root.sink
                    enabled: root.outputs.length > 0
                    onChosen: value => {
                        if (value)
                            Pipewire.preferredDefaultAudioSink = value;
                    }
                }
                Column {
                    width: parent.width
                    spacing: 2
                    visible: root.hasPlayer && !!root.currentPlayer.volumeSupported
                    SectionLabel {
                        text: "APP VOLUME"
                    }
                    HSlider {
                        width: parent.width
                        value: root.hasPlayer ? root.currentPlayer.volume : 0
                        label: "Player volume"
                        onMoved: value => {
                            if (root.hasPlayer)
                                root.currentPlayer.volume = value;
                        }
                    }
                }
            }
        }
    }
}
