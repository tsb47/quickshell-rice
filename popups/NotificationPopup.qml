import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import ".."

Card {
    id: root
    property var ui
    property string message: ""
    property string policy: "muted"
    function timeLabel(stamp) {
        if (!stamp)
            return "";
        return Qt.formatDateTime(new Date(stamp), "h:mm AP");
    }
    function activate(notification, actionIndex, action) {
        if (!action)
            return;
        if (action.id === "diagnose" && notification.crashPid > 0 && notification.appName === "Agents" && String(notification.summary || "").indexOf("Process crashed:") === 0) {
            AgentState.diagnose(notification.crashPid);
            NotificationState.dismiss(notification.id);
            root.ui.close();
            return;
        }
        if (NotificationState.invoke(notification.id, actionIndex))
            return;
        // SwayNC only exposes per-action invocation for its newest banner.
        root.ui.close();
        Quickshell.execDetached(["swaync-client", "-op"]);
    }
    Process {
        id: rule
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.message = JSON.parse(text).message;
                } catch (e) {
                    root.message = "Could not update notification settings";
                }
            }
        }
    }
    implicitHeight: body.implicitHeight + pad * 2
    Flickable {
        anchors.fill: parent
        anchors.margins: root.pad
        clip: true
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar {}
        Column {
            id: body
            width: parent.width
            spacing: 10
            DialogHeader {
                width: parent.width
                symbol: "notifications"
                title: "Notifications"
                meta: NotificationState.available ? NotificationState.count + " retained" : "Service unavailable"
                detail: NotificationState.dnd ? "DND" : ""
            }

            Row {
                width: parent.width
                spacing: 8
                visible: NotificationState.recent.length > 0
                SectionHeader {
                    width: parent.width - clearRecent.width - 8
                    text: "Recent"
                }
                ActionButton {
                    id: clearRecent
                    text: "Clear"
                    symbol: "trash"
                    onClicked: NotificationState.clear()
                }
            }
            Column {
                width: parent.width
                spacing: 8
                visible: NotificationState.recent.length > 0
                Repeater {
                    model: NotificationState.recent
                    Column {
                        id: notice
                        required property var modelData
                        required property int index
                        width: parent.width
                        spacing: 2
                        Row {
                            width: parent.width
                            spacing: 8
                            Rectangle {
                                width: 3
                                height: 16
                                radius: 2
                                color: notice.modelData.urgency === 2 ? Theme.red : Theme.highlight
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: notice.modelData.appName || "Notification"
                                color: Theme.faint
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCaption
                                font.letterSpacing: 1
                                font.capitalization: Font.AllUppercase
                                elide: Text.ElideRight
                                width: parent.width - 76
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Item {
                                width: 1
                                height: 1
                            }
                            Text {
                                text: root.timeLabel(notice.modelData.timestamp)
                                color: Theme.faint
                                font.family: Theme.mono
                                font.pixelSize: Theme.typeCaption
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                        Text {
                            width: parent.width
                            text: notice.modelData.summary || "Notification"
                            color: Theme.text
                            font.family: Theme.font
                            font.pixelSize: Theme.typeBody
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                        Text {
                            width: parent.width
                            visible: text.length > 0
                            text: notice.modelData.body || ""
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCompact
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Flow {
                            width: parent.width
                            spacing: 6
                            visible: (notice.modelData.actions || []).length > 0
                            Repeater {
                                model: notice.modelData.actions || []
                                ActionButton {
                                    required property var modelData
                                    required property int index
                                    text: modelData.label
                                    symbol: modelData.id === "diagnose" ? "agent" : ""
                                    primary: modelData.id === "diagnose"
                                    enabled: (modelData.id === "diagnose" && notice.modelData.crashPid > 0 && notice.modelData.appName === "Agents" && String(notice.modelData.summary || "").indexOf("Process crashed:") === 0) || notice.index === 0
                                    onClicked: root.activate(notice.modelData, index, modelData)
                                }
                            }
                        }
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Theme.border
                            opacity: .55
                            visible: notice.index < NotificationState.recent.length - 1
                        }
                    }
                }
            }
            SectionLabel {
                visible: NotificationState.recent.length === 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: NotificationState.count > 0 ? NotificationState.count + " retained in the notification centre. Recent notifications appear here; open the centre for the full control panel." : "No notifications yet. New notifications will appear here and stay until you clear them."
            }
            Row {
                spacing: 8
                ActionButton {
                    text: "Clear all"
                    symbol: "trash"
                    onClicked: NotificationState.clear()
                }
                ActionButton {
                    text: "Notification center"
                    onClicked: {
                        root.ui.close();
                        Quickshell.execDetached(["swaync-client", "-op"]);
                    }
                }
            }

            SettingToggle {
                width: parent.width
                label: "Do Not Disturb"
                value: NotificationState.dnd
                onChanged: NotificationState.toggle()
            }
            Row {
                spacing: 8
                ActionButton {
                    text: "Quiet for 30 min"
                    onClicked: NotificationState.quiet(30)
                }
                ActionButton {
                    text: "Quiet for 1 hour"
                    onClicked: NotificationState.quiet(60)
                }
            }
            Divider {}
            SectionHeader {
                text: "Per-application notifications"
            }
            Field {
                id: app
                width: parent.width
                placeholderText: "Exact application name, e.g. Firefox"
                Accessible.name: "Notification application name"
            }
            Choice {
                width: parent.width
                value: root.policy
                choices: [
                    {
                        label: "Quiet · keep in history",
                        value: "muted"
                    },
                    {
                        label: "Block entirely",
                        value: "ignored"
                    },
                    {
                        label: "Allow notifications",
                        value: "enabled"
                    }
                ]
                onChosen: value => root.policy = value
            }
            ActionButton {
                text: "Save app preference"
                enabled: app.text.trim().length > 0 && !rule.running
                onClicked: {
                    rule.command = ["python3", Paths.helper("rice-notifications"), "set", app.text, root.policy];
                    rule.running = true;
                }
            }
            BodyText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: root.message
            }
        }
    }
}
