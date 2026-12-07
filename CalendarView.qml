import QtQuick
import QtQuick.Controls as Controls
import "."

Column {
    id: root
    property date now: new Date()
    property date selectedDate: now
    property string style: Theme.calendarStyle
    property string marker: Theme.calendarTheme
    property string weekStart: Theme.calendarWeekStart
    property bool interactive: true
    property bool showWeekNumbers: false
    property int offset: 0
    signal dateActivated(date day)
    readonly property date reference: style === "week" ? new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset * 7) : new Date(now.getFullYear(), now.getMonth() + offset, 1)
    spacing: 8
    onStyleChanged: goToday()
    function sameDay(a, b) {
        return a.toDateString() === b.toDateString();
    }
    function dateAt(index) {
        const first = reference;
        const weekday = weekStart === "sunday" ? first.getDay() : (first.getDay() + 6) % 7;
        return new Date(first.getFullYear(), first.getMonth(), first.getDate() - weekday + index);
    }
    function dayNumber(day) {
        return Date.UTC(day.getFullYear(), day.getMonth(), day.getDate()) / 86400000;
    }
    function isoWeek(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const dayNum = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - dayNum);
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil((((d - yearStart) / 86400000) + 1) / 7);
    }
    function select(day, keyboard) {
        selectedDate = new Date(day.getFullYear(), day.getMonth(), day.getDate());
        if (style === "week") {
            const weekday = weekStart === "sunday" ? now.getDay() : (now.getDay() + 6) % 7;
            offset = Math.floor((dayNumber(selectedDate) - dayNumber(now) + weekday) / 7);
        } else
            offset = (day.getFullYear() - now.getFullYear()) * 12 + day.getMonth() - now.getMonth();
        if (keyboard)
            Qt.callLater(focusSelected);
    }
    function focusSelected() {
        for (let i = 0; i < days.count; i++) {
            const item = days.itemAt(i);
            if (item && sameDay(item.day, selectedDate)) {
                item.forceActiveFocus();
                return;
            }
        }
    }
    function goToday() {
        offset = 0;
        selectedDate = now;
    }
    function browse(delta) {
        if (style === "week")
            select(new Date(selectedDate.getFullYear(), selectedDate.getMonth(), selectedDate.getDate() + delta * 7), false);
        else {
            const first = new Date(reference.getFullYear(), reference.getMonth() + delta, 1);
            const last = new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate();
            select(new Date(first.getFullYear(), first.getMonth(), Math.min(selectedDate.getDate(), last)), false);
        }
    }
    Row {
        width: parent.width
        spacing: 4
        ActionButton {
            id: previous
            symbol: "left"
            tooltip: root.style === "week" ? "Previous week" : "Previous month"
            enabled: root.interactive
            onClicked: root.browse(-1)
        }
        Controls.AbstractButton {
            width: parent.width - previous.width - next.width - 8
            height: 36
            enabled: root.interactive
            hoverEnabled: true
            focusPolicy: Qt.StrongFocus
            Accessible.name: "Return to today"
            onClicked: root.goToday()
            background: Rectangle {
                color: "transparent"
                radius: Theme.smallRadius
                border.width: parent.activeFocus ? 1 : 0
                border.color: Theme.text
            }
            contentItem: Text {
                text: root.style === "week" ? "Week of " + Qt.formatDateTime(root.dateAt(0), "d MMM yyyy") : Qt.formatDateTime(root.reference, "MMMM yyyy")
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.typeLabel
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Hint {
                visible: parent.hovered
                text: "Return to today"
            }
        }
        ActionButton {
            id: next
            symbol: "right"
            tooltip: root.style === "week" ? "Next week" : "Next month"
            enabled: root.interactive
            onClicked: root.browse(1)
        }
    }
    Row {
        width: parent.width
        spacing: 4
        Column {
            visible: root.showWeekNumbers
            width: visible ? 24 : 0
            spacing: 4
            Text {
                width: parent.width
                height: 20
                text: "W"
                horizontalAlignment: Text.AlignHCenter
                color: Theme.faint
                font.family: Theme.font
                font.pixelSize: Theme.typeCaption
            }
            Repeater {
                model: root.style === "week" ? 1 : 6
                Text {
                    required property int index
                    width: parent.width
                    height: root.style === "compact" ? 22 : root.style === "week" ? 36 : 27
                    text: root.isoWeek(root.dateAt(index * 7))
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Theme.faint
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCaption
                }
            }
        }
        Grid {
            width: parent.width - (root.showWeekNumbers ? 28 : 0)
            columns: 7
            spacing: 4
            Repeater {
                model: root.weekStart === "sunday" ? ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"] : ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                Text {
                    required property string modelData
                    width: (parent.width - 24) / 7
                    height: 20
                    text: modelData
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.faint
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCompact
                }
            }
            Repeater {
                id: days
                model: root.style === "week" ? 7 : 42
                Controls.AbstractButton {
                    id: cell
                    required property int index
                    readonly property date day: root.dateAt(index)
                    readonly property bool today: root.sameDay(day, root.now)
                    readonly property bool selected: root.sameDay(day, root.selectedDate)
                    width: (parent.width - 24) / 7
                    height: root.style === "compact" ? 22 : root.style === "week" ? 36 : 27
                    enabled: root.interactive
                    hoverEnabled: true
                    focusPolicy: selected ? Qt.StrongFocus : Qt.ClickFocus
                    Accessible.name: Qt.formatDateTime(day, "dddd, d MMMM yyyy")
                    Accessible.role: Accessible.Button
                    Accessible.description: "Select date; double-click or press Enter to open calendar"
                    // Keep the grid stable between clicks on an adjacent-month day.
                    onClicked: root.selectedDate = day
                    onDoubleClicked: {
                        root.selectedDate = day;
                        root.dateActivated(root.selectedDate);
                    }
                    Keys.onPressed: event => {
                        const delta = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : event.key === Qt.Key_Up ? -7 : event.key === Qt.Key_Down ? 7 : 0;
                        if (delta)
                            root.select(new Date(day.getFullYear(), day.getMonth(), day.getDate() + delta), true);
                        else if (event.key === Qt.Key_Home) {
                            root.goToday();
                            Qt.callLater(root.focusSelected);
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.select(day, false);
                            root.dateActivated(root.selectedDate);
                        } else
                            return;
                        event.accepted = true;
                    }
                    background: Rectangle {
                        radius: Theme.smallRadius
                        color: cell.today ? (root.marker === "filled" ? Theme.accent : root.marker === "soft" ? Theme.selected : "transparent") : cell.hovered ? Theme.hover : "transparent"
                        border.width: cell.activeFocus ? 2 : cell.selected || (cell.today && root.marker === "outline") ? 1 : 0
                        border.color: cell.selected || cell.activeFocus ? Theme.text : Theme.accent
                    }
                    contentItem: Text {
                        text: cell.day.getDate()
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.family: Theme.font
                        font.pixelSize: Theme.typeBody
                        font.weight: cell.today ? Font.Bold : Font.Normal
                        color: cell.today ? (root.marker === "filled" ? Theme.bg : Theme.accent) : root.style === "week" || cell.day.getMonth() === root.reference.getMonth() ? Theme.text : Theme.faint
                    }
                    Hint {
                        visible: cell.hovered
                        text: Qt.formatDateTime(cell.day, "dddd, d MMMM yyyy") + " · Double-click to open"
                    }
                }
            }
        }
    }
}
