import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import ".."

// Bottom sheet: a full now-playing surface with artwork, seek, transport and
// the system output level, all without leaving the desktop.
Item {
    id: root

    property var ui
    property var settings
    property var player: null
    property var sink: Pipewire.defaultAudioSink

    readonly property bool hasPlayer: !!player
    readonly property bool drawerActive: !!ui && ui.drawer === "media"
    readonly property bool playing: hasPlayer && player.playbackState === MprisPlaybackState.Playing
    readonly property real length: hasPlayer && player.length > 0 ? player.length : 0
    readonly property bool canSeek: hasPlayer && !!player.canSeek && length > 0
    readonly property real position: hasPlayer && player.position > 0 ? player.position : 0
    readonly property int volume: sink && sink.audio ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)

    function clock(seconds) {
        if (!isFinite(seconds) || seconds <= 0)
            return "0:00";
        const total = Math.floor(seconds);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total % 3600 / 60);
        const s = total % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : String(m)) + ":" + String(s).padStart(2, "0");
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.drawerActive && root.playing
        onTriggered: if (root.player)
            root.player.positionChanged()
    }

    Row {
        anchors.fill: parent
        anchors.margins: 20
        anchors.leftMargin: 22
        spacing: 22

        // Album sleeve ----------------------------------------------------
        Rectangle {
            width: parent.height
            height: parent.height
            radius: 14
            clip: true
            color: Theme.accentFill(0.10)
            border.width: 1
            border.color: Theme.accentFill(0.24)

            Image {
                id: art
                anchors.fill: parent
                source: root.hasPlayer && root.player.trackArtUrl ? root.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Icon {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                name: "media"
                width: 46
                height: 46
                color: Theme.accent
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
        }

        // Track, seek and transport --------------------------------------
        Column {
            width: parent.width - parent.height - 44 - 176
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Row {
                width: parent.width
                spacing: 8
                SectionLabel {
                    text: "NOW PLAYING"
                    anchors.verticalCenter: parent.verticalCenter
                }
                Item {
                    width: Math.max(0, parent.width - 180)
                    height: 1
                }
                ActionButton {
                    text: "Close"
                    symbol: "close"
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: root.ui.closeDrawer()
                }
            }

            Text {
                width: parent.width
                text: root.hasPlayer ? (root.player.trackTitle || "Unknown title") : "Nothing playing"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: root.hasPlayer ? 22 : 18
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Row {
                width: parent.width
                spacing: 10
                Text {
                    width: Math.max(0, parent.width - 200)
                    text: root.hasPlayer ? (root.player.trackArtist || "Unknown artist") : "Start a track in any media player and it will appear here."
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCompact
                    elide: Text.ElideRight
                }
                Text {
                    visible: root.hasPlayer
                    text: root.hasPlayer ? (root.player.identity || "") : ""
                    color: Theme.faint
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCaption
                    elide: Text.ElideRight
                    width: 180
                    horizontalAlignment: Text.AlignRight
                }
            }
            Text {
                width: parent.width
                visible: root.hasPlayer && !!root.player.trackAlbum
                text: root.hasPlayer ? (root.player.trackAlbum || "") : ""
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeSmall
                elide: Text.ElideRight
            }

            Item {
                width: 1
                height: 3
            }

            HSlider {
                width: parent.width
                from: 0
                to: 1
                stepSize: 0.001
                enabled: root.canSeek
                value: root.length > 0 ? Math.max(0, Math.min(1, root.position / root.length)) : 0
                label: "Seek"
                onMoved: value => {
                    if (root.canSeek)
                        root.player.position = value * root.length;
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
                    width: parent.width - 90
                    height: 1
                }
                Text {
                    text: root.clock(root.length)
                    color: Theme.faint
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeCaption
                }
            }

            Row {
                spacing: 8
                ActionButton {
                    text: "−10s"
                    enabled: root.hasPlayer && root.player.canSeek
                    onClicked: root.player.seek(-10)
                }
                ActionButton {
                    symbol: "left"
                    tooltip: "Previous track"
                    enabled: root.hasPlayer && root.player.canGoPrevious
                    onClicked: root.player.previous()
                }
                ActionButton {
                    symbol: root.playing ? "pause" : "play"
                    text: root.playing ? "Pause" : "Play"
                    primary: true
                    enabled: root.hasPlayer && root.player.canTogglePlaying
                    onClicked: root.player.togglePlaying()
                }
                ActionButton {
                    symbol: "right"
                    tooltip: "Next track"
                    enabled: root.hasPlayer && root.player.canGoNext
                    onClicked: root.player.next()
                }
                ActionButton {
                    text: "+10s"
                    enabled: root.hasPlayer && root.player.canSeek
                    onClicked: root.player.seek(10)
                }
            }
        }

        // System output level ---------------------------------------------
        Column {
            width: 176
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Row {
                width: parent.width
                spacing: 6
                SectionHeader {
                    width: parent.width - 44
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
                text: root.volume + "%"
                color: Theme.subtext
                font.family: Theme.mono
                font.pixelSize: Theme.typeSmall
            }
            Item {
                width: 1
                height: 2
            }
            SectionLabel {
                text: root.sink ? (root.sink.description || root.sink.name || "Audio output") : "No audio output"
                width: parent.width
                elide: Text.ElideRight
            }
        }
    }
}
