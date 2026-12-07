import QtQuick
import "."

Row {
    id: root
    property var node
    property string label: "Volume"
    property string symbol: "audio"
    spacing: 8
    height: 38
    ActionButton {
        width: 38
        height: 38
        symbol: root.node && root.node.audio && root.node.audio.muted ? "muted" : root.symbol
        tooltip: root.node && root.node.audio && root.node.audio.muted ? "Unmute" : "Mute"
        enabled: !!root.node && !!root.node.audio
        onClicked: root.node.audio.muted = !root.node.audio.muted
    }
    HSlider {
        width: Math.max(20, root.width - 102)
        label: root.label
        value: root.node && root.node.audio ? root.node.audio.volume : 0
        enabled: !!root.node && !!root.node.audio
        onMoved: value => root.node.audio.volume = value
    }
    Text {
        width: 48
        height: 38
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignRight
        text: root.node && root.node.audio ? Math.round(root.node.audio.volume * 100) + "%" : "—"
        font.family: Theme.mono
        font.pixelSize: Theme.typeCompact
        color: Theme.text
    }
}
