import QtQuick
import Quickshell
import ".."

Card {
    id: root
    property var ui
    property var settings
    readonly property var options: ModuleSettings.options("clock", settings.data.bar_widget_settings)
    readonly property date now: options.zone === "utc" ? new Date(clock.date.getTime() + clock.date.getTimezoneOffset() * 60000) : clock.date
    function openDate(day) {
        Quickshell.execDetached(["gnome-calendar", "--date", Qt.formatDateTime(day, "yyyy-MM-dd")]);
        root.ui.close();
    }
    SystemClock {
        id: clock
        precision: root.options.seconds ? SystemClock.Seconds : SystemClock.Minutes
    }
    implicitHeight: body.implicitHeight + pad * 2
    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 12
        DialogHeader {
            width: parent.width
            symbol: "clock"
            title: "Clock"
            meta: Qt.formatDateTime(root.now, "dddd, d MMMM") + (root.options.zone === "utc" ? " · UTC" : "")
        }
        Text {
            visible: Theme.calendarStyle !== "compact"
            text: Qt.formatDateTime(root.now, root.options.format24 ? "HH:mm" : "h:mm AP")
            font.family: Theme.mono
            font.pixelSize: Theme.typeGlyph
            color: Theme.text
        }
        CalendarView {
            id: calendar
            width: parent.width
            now: root.now
            showWeekNumbers: !!root.options.weekNumbers
            onDateActivated: day => root.openDate(day)
        }
        Row {
            spacing: 8
            ActionButton {
                text: "Today"
                onClicked: calendar.goToday()
            }
            ActionButton {
                text: "Open selected date"
                symbol: "calendar"
                tooltip: Qt.formatDateTime(calendar.selectedDate, "dddd, d MMMM yyyy")
                onClicked: root.openDate(calendar.selectedDate)
            }
        }
        SettingToggle {
            width: parent.width
            label: "Show ISO week numbers"
            value: !!root.options.weekNumbers
            onChanged: value => {
                const all = JSON.parse(JSON.stringify(root.settings.data.bar_widget_settings));
                all.clock = Object.assign({}, root.options, {
                    weekNumbers: value
                });
                root.settings.change("bar_widget_settings", all);
            }
        }
        Choice {
            width: parent.width
            value: root.settings.data.calendar_week_start
            choices: [
                {
                    label: "Week starts Monday",
                    value: "monday"
                },
                {
                    label: "Week starts Sunday",
                    value: "sunday"
                }
            ]
            onChosen: value => root.settings.change("calendar_week_start", value)
        }
        Divider {}
        SectionLabel {
            text: "Bar clock format · right-click the clock to cycle"
            width: parent.width
            wrapMode: Text.WordWrap
        }
        Choice {
            width: parent.width
            value: ModuleSettings.clockFormat(root.options)
            choices: ModuleSettings.clockFormats
            onChosen: value => ModuleSettings.setClockFormat(root.settings, value)
        }
        ActionButton {
            text: "Calendar agenda…"
            symbol: "calendar"
            onClicked: root.ui.settingsTo("agenda")
        }
        ActionButton {
            text: "Configure clock button…"
            symbol: "settings"
            onClicked: root.ui.configureModule("clock")
        }
    }
}
