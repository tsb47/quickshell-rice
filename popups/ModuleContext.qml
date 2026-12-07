import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import "../Schema.js" as Schema
import ".."

Card {
    id: root
    property var bar
    readonly property string moduleId: bar.ui.contextModule
    readonly property string page: ModuleSettings.page(moduleId)
    implicitHeight: body.implicitHeight + pad * 2
    Column {
        id: body
        x: parent.pad
        y: parent.pad
        width: parent.width - parent.pad * 2
        spacing: 6
        DialogHeader {
            width: parent.width
            symbol: root.moduleId === "weather" ? "" : root.moduleId === "dictation" ? "mic" : root.moduleId
            glyph: root.moduleId === "weather" ? "☁" : ""
            title: Schema.names[root.moduleId] || "Options"
            meta: "Button options"
        }
        MenuRow {
            width: parent.width
            text: "Configure this button…"
            symbol: "settings"
            onClicked: root.bar.ui.configureModule(root.moduleId)
        }
        MenuRow {
            visible: root.page.length > 0
            width: parent.width
            text: root.moduleId === "dictation" ? "Dictation status & microphone…" : Schema.names[root.moduleId] + " settings…"
            onClicked: root.bar.ui.settingsTo(root.page)
        }
        MenuRow {
            visible: root.moduleId === "workspaces" || root.moduleId === "title"
            width: parent.width
            text: "Workspaces & windows…"
            onClicked: root.bar.ui.open("workspaces", root.bar.screenName, true)
        }
        MenuRow {
            visible: root.moduleId === "weather"
            width: parent.width
            text: "Refresh weather"
            symbol: "restart"
            onClicked: {
                WeatherState.refresh(true);
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "weather"
            width: parent.width
            text: "Open forecast"
            symbol: "calendar"
            onClicked: {
                root.bar.ui.open("weather", root.bar.screenName, true);
            }
        }
        MenuRow {
            visible: root.moduleId === "weather"
            width: parent.width
            text: "Send weather as notification"
            symbol: "notifications"
            onClicked: {
                WeatherState.notify();
                root.bar.ui.close();
            }
        }
        Repeater {
            model: root.moduleId === "clock" ? ModuleSettings.clockFormats : []
            MenuRow {
                required property var modelData
                width: parent.width
                text: modelData.label
                symbol: "clock"
                active: ModuleSettings.clockFormat(ModuleSettings.options("clock", root.bar.options)) === modelData.value
                onClicked: {
                    ModuleSettings.setClockFormat(root.bar.settings, modelData.value);
                    root.bar.ui.close();
                }
            }
        }
        MenuRow {
            visible: root.moduleId === "battery"
            width: parent.width
            text: "Cycle battery display"
            symbol: "battery"
            onClicked: {
                const widget = root.bar.targetFor("battery");
                if (widget && widget.cycleBattery)
                    widget.cycleBattery();
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "network"
            width: parent.width
            text: Networking.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on"
            symbol: "network"
            onClicked: {
                Networking.wifiEnabled = !Networking.wifiEnabled;
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "bluetooth"
            width: parent.width
            text: (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled) ? "Turn Bluetooth off" : "Turn Bluetooth on"
            symbol: "bluetooth"
            enabled: !!Bluetooth.defaultAdapter
            onClicked: {
                const adapter = Bluetooth.defaultAdapter;
                if (adapter)
                    adapter.enabled = !adapter.enabled;
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "media" && !!root.bar.player
            width: parent.width
            text: "Next track"
            symbol: "media"
            enabled: !!root.bar.player && root.bar.player.canGoNext
            onClicked: {
                if (root.bar.player.canGoNext)
                    root.bar.player.next();
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "media" && !!root.bar.player
            width: parent.width
            text: (root.bar.player && root.bar.player.isPlaying) ? "Pause" : "Play"
            symbol: "media"
            enabled: !!root.bar.player && root.bar.player.canTogglePlaying
            onClicked: {
                if (root.bar.player.canTogglePlaying)
                    root.bar.player.togglePlaying();
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "display"
            width: parent.width
            text: "Open display panel"
            symbol: "screen"
            onClicked: {
                root.bar.ui.open("display", root.bar.screenName, true);
            }
        }
        MenuRow {
            visible: root.moduleId === "audio"
            width: parent.width
            text: "Open sound panel"
            symbol: "audio"
            onClicked: {
                root.bar.ui.open("audio", root.bar.screenName, true);
            }
        }
        MenuRow {
            visible: root.moduleId === "notifications"
            width: parent.width
            text: "Open notifications dialog"
            symbol: "notifications"
            onClicked: {
                root.bar.ui.open("notifications", root.bar.screenName, true);
            }
        }
        MenuRow {
            visible: root.moduleId === "power"
            width: parent.width
            text: "Open power panel"
            symbol: "power"
            onClicked: {
                root.bar.ui.open("power", root.bar.screenName, true);
            }
        }
        MenuRow {
            visible: root.moduleId === "audio"
            width: parent.width
            text: root.bar.sinkMuted ? "Unmute sound" : "Mute sound"
            enabled: !!root.bar.sink && !!root.bar.sink.audio
            onClicked: {
                root.bar.sink.audio.muted = !root.bar.sink.audio.muted;
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "notifications"
            width: parent.width
            text: NotificationState.dnd ? "Turn off Do Not Disturb" : "Do Not Disturb"
            onClicked: {
                NotificationState.toggle();
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "notifications"
            width: parent.width
            text: "Quiet for 30 minutes"
            onClicked: {
                NotificationState.quiet(30);
                root.bar.ui.close();
            }
        }
        MenuRow {
            visible: root.moduleId === "dictation" && (DictationState.recording || DictationState.processing)
            width: parent.width
            text: "Cancel dictation"
            onClicked: {
                DictationState.cancel();
                root.bar.ui.close();
            }
        }
        MenuRow {
            width: parent.width
            text: "Move to More menu"
            onClicked: {
                const values = JSON.parse(JSON.stringify(root.bar.options));
                values[root.moduleId] = Object.assign({}, values[root.moduleId] || {}, {
                    visibility: "overflow"
                });
                root.bar.ui.close();
                root.bar.settings.change("bar_widget_settings", values);
            }
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Use Stage → Bar to restore or rearrange buttons."
        }
    }
}
