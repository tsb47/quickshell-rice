import QtQuick
import Quickshell.Services.Mpris
import ".."

Card {
    id: root
    property var player
    implicitHeight: body.implicitHeight + pad * 2
    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 12
        DialogHeader {
            width: parent.width
            symbol: "media"
            title: "Now playing"
            meta: root.player ? (root.player.identity || "Media player") : "No active player"
            detail: root.player && root.player.playbackState === MprisPlaybackState.Playing ? "Playing" : ""
        }
        Row {
            width: parent.width
            spacing: 12
            Rectangle {
                width: 70
                height: 70
                radius: Theme.smallRadius
                clip: true
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                border.width: 1
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Icon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    name: "media"
                    width: 26
                    height: 26
                    color: Theme.accent
                }
            }
            Column {
                width: parent.width - 90
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text {
                    text: root.player ? root.player.trackTitle || "Media playback" : "No media player is active"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Text {
                    visible: !!(root.player && root.player.trackAlbum)
                    text: root.player ? root.player.trackAlbum : ""
                    width: parent.width
                    elide: Text.ElideRight
                    color: Theme.faint
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                Text {
                    text: root.player ? root.player.trackArtist || "" : "Start music or a video to see it here."
                    width: parent.width
                    wrapMode: Text.WordWrap
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: 12
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 4
            radius: 2
            visible: !!(root.player && root.player.length > 0)
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
            Rectangle {
                width: parent.width * (root.player && root.player.length > 0 ? Math.max(0, Math.min(1, (root.player.position || 0) / root.player.length)) : 0)
                height: parent.height
                radius: 2
                color: Theme.accent
            }
        }
        Row {
            spacing: 8
            ActionButton {
                text: "Previous"
                enabled: !!root.player && root.player.canGoPrevious
                onClicked: root.player.previous()
            }
            ActionButton {
                text: "Play / pause"
                primary: true
                enabled: !!root.player && root.player.canTogglePlaying
                onClicked: root.player.togglePlaying()
            }
            ActionButton {
                text: "Next"
                enabled: !!root.player && root.player.canGoNext
                onClicked: root.player.next()
            }
        }
    }
}
