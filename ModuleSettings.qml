pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "SettingsIndex.js" as SettingsIndex

Singleton {
    id: root
    property var definitions: ({})
    readonly property var workspaceStyles: [
        {
            label: "Numbers (minimal)",
            value: "numbers"
        },
        {
            label: "Accent text (minimal)",
            value: "accent"
        },
        {
            label: "Hairline outline (minimal)",
            value: "outline"
        },
        {
            label: "Brackets (minimal)",
            value: "bracket"
        },
        {
            label: "Underline",
            value: "underline"
        },
        {
            label: "Minimal marks",
            value: "minimal"
        },
        {
            label: "Dots",
            value: "dots"
        },
        {
            label: "Dashes · Ryoku",
            value: "dashes"
        },
        {
            label: "Outlined pills",
            value: "pills"
        },
        {
            label: "Greek letters · Ryoku",
            value: "greek"
        },
        {
            label: "Kanji numbers · Ryoku",
            value: "kanji"
        },
        {
            label: "Workspace glyph · Omarchy",
            value: "omarchy"
        },
        {
            label: "Inverted selection",
            value: "inverted"
        }
    ]
    readonly property var clockFormats: [
        {
            label: "24-hour time",
            value: "24"
        },
        {
            label: "12-hour time",
            value: "12"
        },
        {
            label: "Date and time",
            value: "date"
        },
        {
            label: "Stacked time and date",
            value: "stacked"
        },
        {
            label: "Analog",
            value: "analog"
        }
    ]
    FileView {
        path: Qt.resolvedUrl("bar-modules.json").toString().replace("file://", "")
        blockLoading: true
        onLoaded: root.definitions = JSON.parse(text())
    }
    function options(id, all) {
        const saved = (all || {})[id] || {};
        const result = Object.assign({
            priority: 50,
            maxWidth: 120,
            visibility: "auto",
            clickAction: "default"
        }, definitions[id] || {}, saved);
        if (!saved.visibility && saved.relevant)
            result.visibility = "active";
        return result;
    }
    function labelMode(id, option) {
        if (option.display !== undefined)
            return option.display;
        if (option.labels === false)
            return "icon";
        if (id === "audio")
            return option.percentage === false ? "icon" : "percentage";
        if (id === "battery")
            return option.remaining ? (option.percentage === false ? "time" : "both") : (option.percentage === false ? "icon" : "percentage");
        if (id === "network")
            return option.name === false ? "icon" : "name";
        if (id === "bluetooth")
            return option.count === false ? "icon" : "count";
        if (id === "weather")
            return option.showTemperature === false ? "icon" : "both";
        if (id === "notifications")
            return "count";
        if (id === "media")
            return option.artist ? "artist" : "title";
        if (id === "system")
            return option.metric || "both";
        if (id === "agent")
            return option.display || "icon";
        return "icon";
    }
    function displayChoices(id) {
        return ({
                audio: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Volume percentage",
                        value: "percentage"
                    }
                ],
                battery: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Percentage",
                        value: "percentage"
                    },
                    {
                        label: "Remaining time",
                        value: "time"
                    },
                    {
                        label: "Percentage and time",
                        value: "both"
                    }
                ],
                network: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Connection name",
                        value: "name"
                    }
                ],
                bluetooth: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Connected device count",
                        value: "count"
                    }
                ],
                weather: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Icon and temperature",
                        value: "both"
                    }
                ],
                notifications: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Retained notification count",
                        value: "count"
                    }
                ],
                media: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Track title",
                        value: "title"
                    },
                    {
                        label: "Artist and title",
                        value: "artist"
                    }
                ],
                system: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "CPU",
                        value: "cpu"
                    },
                    {
                        label: "Memory",
                        value: "memory"
                    },
                    {
                        label: "CPU and memory",
                        value: "both"
                    }
                ],
                agent: [
                    {
                        label: "Icon only",
                        value: "icon"
                    },
                    {
                        label: "Today's cost",
                        value: "cost"
                    }
                ]
            })[id] || [];
    }
    function page(id) {
        return SettingsIndex.pageForModule(id);
    }
    function popup(id) {
        const spec = ({
                clock: {
                    width: 310,
                    alignRight: false
                },
                weather: {
                    width: 540
                },
                agent: {
                    width: 420
                },
                windows: {
                    width: 440
                },
                workspaces: {
                    width: 440
                },
                network: {
                    width: 450
                },
                bluetooth: {
                    width: 430
                },
                audio: {
                    width: 400
                },
                notifications: {
                    width: 380
                },
                system: {
                    width: 400
                },
                media: {
                    width: 380
                },
                battery: {
                    width: 350
                }
            })[id] || {};
        return {
            width: spec.width || 350,
            alignRight: spec.alignRight !== false
        };
    }
    function clockFormat(o) {
        return o.style === "analog" ? "analog" : o.style === "stacked" ? "stacked" : o.showDate ? "date" : o.format24 === false ? "12" : "24";
    }
    function clockPatch(o, format) {
        return Object.assign({}, o, {
            style: format === "stacked" || format === "analog" ? format : "digital",
            format24: format !== "12",
            showDate: format === "date" || format === "stacked"
        });
    }
    function setClockFormat(settings, format) {
        const all = JSON.parse(JSON.stringify(settings.data.bar_widget_settings));
        all.clock = clockPatch(options("clock", all), format);
        settings.change("bar_widget_settings", all);
    }
    function actions(id) {
        return ({
                audio: "Left: sound controls · Scroll: volume · Middle: mute",
                clock: "Left: calendar · Right: style menu · Middle: cycle format",
                workspaces: "Click: switch workspace · Scroll: previous/next · Right: options",
                dictation: "Left: start/stop · While processing: controls",
                notifications: "Left: notification history · Middle: Do Not Disturb",
                terminal: "Left: show/hide terminal",
                title: "Left: window switcher",
                settings: "Left: open settings",
                weather: "Left: forecast · Right: send notification · Middle: refresh",
                display: "Left: brightness & scaling · Scroll: brightness",
                media: "Hover: player · Left: play/pause & pin · Middle: next · Scroll: previous/next",
                bluetooth: "Left: devices · Middle: toggle radio",
                battery: "Left: battery details · Middle: cycle display",
                stage: "Left: open Stage & settings",
                agent: "Left: agents panel · Right: launch OpenCode · Middle: refresh usage"
            })[id] || "Left: quick controls";
    }
}
