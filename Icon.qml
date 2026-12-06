import QtQuick
import "."
import "IconPaths.js" as IconPaths

Image {
    id: root
    property string name: ""
    property color color: Theme.text
    property real level: 1
    width: 18
    height: 18
    sourceSize.width: Math.round(width * Screen.devicePixelRatio)
    sourceSize.height: Math.round(height * Screen.devicePixelRatio)
    fillMode: Image.PreserveAspectFit
    readonly property string glyphPath: root.name === "audio" ? IconPaths.audio(root.level) : root.name === "battery" ? IconPaths.battery(root.level) : IconPaths.path(root.name)
    source: glyphPath.length > 0 ? "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" color="' + color.toString() + '" fill="none" stroke="' + color.toString() + '" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">' + glyphPath + '</svg>') : ""
    Text {
        anchors.centerIn: parent
        visible: root.name.length > 0 && root.status === Image.Error
        text: root.name === "close" ? "×" : "•"
        color: root.color
        font.pixelSize: root.height
    }
}
