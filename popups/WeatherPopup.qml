import QtQuick
import Quickshell
import ".."

Card {
    id: root
    property var ui
    property var settings

    pad: 18

    readonly property var options: ModuleSettings.options("weather", settings.data.bar_widget_settings)
    implicitWidth: 540
    implicitHeight: body.implicitHeight + pad * 2

    function setOption(key, value) {
        const data = JSON.parse(JSON.stringify(settings.data.bar_widget_settings));
        data.weather = Object.assign({}, data.weather || {}, {
            [key]: value
        });
        settings.change("bar_widget_settings", data);
    }
    function applyState() {
        WeatherState.unitOverride = root.options.unit || "";
        WeatherState.locationOverride = root.options.location || "";
        WeatherState.refreshMinutes = root.options.refreshMinutes || 15;
    }
    Component.onCompleted: applyState()
    onOptionsChanged: applyState()

    Column {
        id: body
        x: root.pad
        y: root.pad
        width: parent.width - root.pad * 2
        spacing: 14

        DialogHeader {
            width: parent.width
            glyph: WeatherState.icon || "☁"
            title: "Weather"
            meta: WeatherState.locationName
            detail: WeatherState.condition
        }
        SectionLabel {
            visible: WeatherState.stale
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Cached forecast · " + WeatherState.cachedLabel + ". Refreshing will retry automatically."
        }

        Row {
            visible: !!WeatherState.current
            width: parent.width
            spacing: 18

            Text {
                id: currentIcon
                anchors.verticalCenter: parent.verticalCenter
                text: WeatherState.icon || "—"
                color: Theme.accent
                font.family: Theme.mono
                font.pixelSize: Theme.typeGlyphHuge
            }

            Row {
                id: currentReading
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Text {
                    text: WeatherState.temperature === "" ? "—" : WeatherState.temperature
                    color: Theme.text
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeGlyphXL
                    font.bold: true
                }
                Text {
                    text: WeatherState.current ? "°" + WeatherState.unitLetter : ""
                    color: Theme.subtext
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeSubtitle
                    anchors.top: parent.top
                    anchors.topMargin: 8
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                width: Math.max(0, parent.width - currentIcon.implicitWidth - currentReading.implicitWidth - parent.spacing * 2)
                Text {
                    text: WeatherState.condition || ""
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLabel
                    font.weight: Font.Medium
                    width: parent.width
                    elide: Text.ElideRight
                }
                Text {
                    text: "Feels like " + (WeatherState.feels || "—")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCompact
                    width: parent.width
                    elide: Text.ElideRight
                }
                Text {
                    text: "Wind " + (WeatherState.wind || "—")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCompact
                    width: parent.width
                    elide: Text.ElideRight
                }
                Text {
                    text: "Humidity " + (WeatherState.humidity || "—")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pixelSize: Theme.typeCompact
                    width: parent.width
                    elide: Text.ElideRight
                }
            }
        }

        Text {
            visible: !WeatherState.current
            text: WeatherState.loading ? "Fetching forecast…" : "Weather unavailable" + (WeatherState.error ? " · " + WeatherState.error : "")
            color: Theme.subtext
            font.family: Theme.font
            font.pixelSize: Theme.typeCompact
            font.italic: true
        }

        Rectangle {
            visible: WeatherState.forecastDays.length > 0
            width: parent.width
            height: 1
            color: Theme.border
        }

        SectionLabel {
            visible: WeatherState.forecastDays.length > 0
            text: "Forecast"
        }

        Grid {
            id: forecastGrid
            visible: WeatherState.forecastDays.length > 0
            width: parent.width
            readonly property int days: WeatherState.forecastDays.length
            readonly property int cols: Math.max(1, Math.min(days, Math.floor(width / 110)))
            readonly property real dayWidth: Math.max(1, (width - Math.max(0, cols - 1) * columnSpacing) / Math.max(1, cols))
            columns: cols
            columnSpacing: 14
            rowSpacing: 16
            Repeater {
                model: WeatherState.forecastDays
                Column {
                    required property var modelData
                    width: forecastGrid.dayWidth
                    spacing: 5
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.icon || "—"
                        color: Theme.accent
                        font.family: Theme.mono
                        font.pixelSize: Theme.typeHero
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String(modelData.label || "").toUpperCase()
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pixelSize: Theme.typeSmall
                        font.letterSpacing: 1
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8
                        Text {
                            text: modelData.max
                            color: Theme.text
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeBody
                        }
                        Text {
                            text: modelData.min
                            color: Theme.faint
                            font.family: Theme.mono
                            font.pixelSize: Theme.typeBody
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }

        SectionLabel {
            text: "Location & units"
        }

        Column {
            width: parent.width
            spacing: 10
            Field {
                id: locationField
                width: parent.width
                text: root.options.location || ""
                placeholderText: "City, postcode or lat,long"
                onEditingFinished: {
                    root.setOption("location", text.trim());
                    WeatherState.locationOverride = text.trim();
                    WeatherState.refresh(true);
                }
            }
            Row {
                width: parent.width
                spacing: 10
                Choice {
                    id: unitChoice
                    width: 200
                    value: root.options.unit || ""
                    choices: [
                        {
                            label: "Automatic units",
                            value: ""
                        },
                        {
                            label: "Metric (°C)",
                            value: "metric"
                        },
                        {
                            label: "Imperial (°F)",
                            value: "imperial"
                        }
                    ]
                    onChosen: value => {
                        root.setOption("unit", value);
                        WeatherState.unitOverride = value;
                    }
                }
                ActionButton {
                    id: autoButton
                    text: "Use auto location"
                    tooltip: "Use automatic IP-based location"
                    onClicked: {
                        root.setOption("location", "");
                        locationField.text = "";
                        WeatherState.locationOverride = "";
                        WeatherState.refresh(true);
                    }
                }
                Item {
                    width: Math.max(0, parent.width - unitChoice.width - autoButton.width - parent.spacing * 2)
                }
            }
        }

        Flow {
            width: parent.width
            spacing: 10
            ActionButton {
                text: "Refresh"
                symbol: "restart"
                tooltip: "Refresh weather"
                onClicked: WeatherState.refresh(true)
            }
            ActionButton {
                text: "Send as notification"
                tooltip: "Show the full forecast as a notification"
                onClicked: WeatherState.notify()
            }
            ActionButton {
                text: "Configure weather button…"
                symbol: "settings"
                onClicked: root.ui.configureModule("weather")
            }
        }
    }
}
