import QtQuick
import ".."

Card {
    id: root
    property var ui
    Component.onCompleted: DictationState.refresh()
    implicitHeight: body.implicitHeight + pad * 2
    Column {
        id: body
        x: parent.pad
        y: parent.pad
        width: parent.width - parent.pad * 2
        spacing: 10
        DialogHeader {
            width: parent.width
            symbol: "mic"
            title: "Dictation"
            meta: DictationState.label
        }
        SectionLabel {
            text: DictationState.label
            width: parent.width
            wrapMode: Text.WordWrap
        }
        ActionButton {
            text: DictationState.recording ? "Stop and transcribe" : "Start dictation"
            enabled: !DictationState.processing && !DictationState.busy
            onClicked: DictationState.toggle(root.ui)
        }
        ActionButton {
            visible: DictationState.recording || DictationState.processing
            text: "Cancel"
            enabled: !DictationState.busy
            onClicked: DictationState.cancel()
        }
        SectionLabel {
            visible: DictationState.error.length > 0
            text: DictationState.error
            color: Theme.red
            width: parent.width
            wrapMode: Text.WordWrap
        }
        ActionButton {
            text: "Microphone & dictation settings…"
            onClicked: root.ui.settingsTo("dictation")
        }
    }
}
