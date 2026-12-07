import QtQuick
import "."

Column {
    id: root
    property var ui
    Component.onCompleted: DictationState.refresh()
    spacing: 18
    PageTitle {
        text: "Dictation"
    }
    Row {
        spacing: 12
        Icon {
            name: "mic"
            width: 32
            height: 32
            color: DictationState.recording ? Theme.red : Theme.accent
        }
        Text {
            text: DictationState.label
            height: 32
            verticalAlignment: Text.AlignVCenter
            font.family: Theme.font
            font.pixelSize: Theme.typeSubtitle
            color: Theme.text
        }
    }
    SectionLabel {
        text: "Super+Alt+D starts or stops dictation. Super+Alt+X cancels without inserting text."
        width: parent.width
        wrapMode: Text.WordWrap
    }
    SectionLabel {
        text: "Text is inserted into the focused application. The bar microphone shows recording and transcription status."
        width: parent.width
        wrapMode: Text.WordWrap
    }
    Row {
        spacing: 8
        ActionButton {
            text: DictationState.recording ? "Stop & transcribe" : "Start dictation"
            primary: true
            enabled: !DictationState.processing && !DictationState.busy
            onClicked: DictationState.toggle(root.ui)
        }
        ActionButton {
            text: "Cancel"
            enabled: !DictationState.busy && (DictationState.recording || DictationState.processing)
            onClicked: DictationState.cancel()
        }
    }
    SectionLabel {
        visible: DictationState.error.length > 0
        text: DictationState.error
        color: Theme.red
        width: parent.width
        wrapMode: Text.WordWrap
    }
    SectionLabel {
        text: "Uses your configured local Voxtype model, microphone, and output settings."
        width: parent.width
        wrapMode: Text.WordWrap
    }
}
