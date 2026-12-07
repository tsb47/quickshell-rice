import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import "."

Flickable {
    id: root
    property var ui
    property var sources: []
    property var events: []
    property string selected: ""
    property string message: "Choose a calendar to show its events."
    property bool failed: false
    property bool queued: false
    readonly property string helper: Quickshell.env("RICE_AGENDA_HELPER") || Paths.helper("rice-agenda")
    clip: true
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {}
    function refresh() {
        if (query.running || choose.running) {
            queued = true;
            return;
        }
        queued = false;
        events = [];
        failed = false;
        query.command = ["python3", helper, "events", Qt.formatDateTime(calendar.selectedDate, "yyyy-MM-dd")];
        query.running = true;
    }
    Component.onCompleted: listing.running = true
    Timer {
        id: debounce
        interval: 180
        onTriggered: root.refresh()
    }
    Process {
        id: listing
        command: ["python3", root.helper, "sources"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.sources = r.sources || [];
                    root.selected = r.selected || "";
                    if (!r.ok) {
                        root.failed = true;
                        root.message = r.message;
                    }
                } catch (e) {
                    root.failed = true;
                    root.message = "Could not read calendar sources";
                }
            }
        }
        onExited: (code, status) => {
            if (code === 0)
                debounce.restart();
        }
    }
    Process {
        id: choose
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.ok)
                        root.selected = r.selected;
                    else {
                        root.failed = true;
                        root.message = r.message;
                    }
                } catch (e) {
                    root.failed = true;
                    root.message = "Could not select calendar";
                }
            }
        }
        onExited: (code, status) => {
            if (code === 0)
                debounce.restart();
        }
    }
    Process {
        id: query
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.queued)
                    return;
                try {
                    const r = JSON.parse(text);
                    root.events = r.events || [];
                    root.message = r.message || "";
                    root.failed = !r.ok;
                } catch (e) {
                    root.failed = true;
                    root.message = "Could not read events";
                }
            }
        }
        onExited: if (root.queued)
            debounce.restart()
    }
    Column {
        id: body
        width: parent.width - 14
        spacing: 14
        Text {
            text: "Calendar agenda"
            font.family: Theme.font
            font.pixelSize: Theme.typeTitle
            color: Theme.text
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Uses calendars configured in GNOME Calendar. Select a source to display events here; the agenda does not modify events."
        }
        Choice {
            width: parent.width
            enabled: !choose.running && !query.running
            value: root.selected
            choices: [
                {
                    label: "Do not show events",
                    value: ""
                }
            ].concat(root.sources.map(s => ({
                        label: s.name,
                        value: s.uid
                    })))
            onChosen: value => {
                root.events = [];
                root.queued = false;
                choose.command = ["python3", root.helper, "select", value];
                choose.running = true;
            }
        }
        CalendarView {
            id: calendar
            width: Math.min(360, parent.width)
            onSelectedDateChanged: debounce.restart()
            onDateActivated: day => {
                if (root.ui.stageEditor)
                    root.ui.stageEditor.requestClose();
                Quickshell.execDetached(["gnome-calendar", "--date", Qt.formatDateTime(day, "yyyy-MM-dd")]);
            }
        }
        Row {
            spacing: 8
            ActionButton {
                text: "Today"
                onClicked: calendar.goToday()
            }
            ActionButton {
                text: query.running ? "Loading…" : "Refresh"
                enabled: !query.running && !listing.running && !choose.running
                onClicked: listing.running = true
            }
            ActionButton {
                text: "Open calendar"
                onClicked: {
                    if (root.ui.stageEditor)
                        root.ui.stageEditor.requestClose();
                    Quickshell.execDetached(["gnome-calendar", "--date", Qt.formatDateTime(calendar.selectedDate, "yyyy-MM-dd")]);
                }
            }
        }
        SectionLabel {
            text: Qt.formatDateTime(calendar.selectedDate, "dddd, d MMMM yyyy")
            width: parent.width
            wrapMode: Text.WordWrap
        }
        Repeater {
            model: root.events
            Column {
                required property var modelData
                width: parent.width
                spacing: 4
                Text {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    text: parent.modelData.title
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLarge
                    color: Theme.text
                }
                SectionLabel {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    text: (parent.modelData.allDay ? "All day" : Qt.formatDateTime(new Date(parent.modelData.start), "HH:mm") + " – " + Qt.formatDateTime(new Date(parent.modelData.end), "HH:mm")) + (parent.modelData.location ? " · " + parent.modelData.location : "")
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.border
                }
            }
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.message
            color: root.failed ? Theme.red : Theme.subtext
        }
    }
}
