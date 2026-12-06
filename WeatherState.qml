pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "WeatherModel.js" as WM

Singleton {
    id: root

    property bool active: false
    property string unitOverride: ""
    property string locationOverride: ""
    property int refreshMinutes: 15
    property var report: null
    property bool loading: false
    property string error: ""
    property int retries: 0
    property double lastSuccess: 0
    property bool pending: false
    readonly property bool stale: !!report && report._cached === true
    readonly property int cachedAge: report && report._cachedAge !== undefined ? Number(report._cachedAge) : 0
    readonly property string cachedLabel: {
        if (!stale)
            return "";
        const minutes = Math.max(1, Math.round(cachedAge / 60));
        return minutes < 90 ? minutes + " min old" : Math.round(minutes / 60) + " h old";
    }

    readonly property string query: {
        const raw = String(locationOverride || "").trim();
        if (raw === "")
            return "";
        if (/^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$/.test(raw))
            return raw.replace(/\s+/g, "");
        return encodeURIComponent(raw);
    }

    readonly property var current: report && report.current_condition && report.current_condition[0] ? report.current_condition[0] : null
    readonly property var area: report && report.nearest_area && report.nearest_area[0] ? report.nearest_area[0] : null
    readonly property string country: area && area.country && area.country[0] ? area.country[0].value : ""
    readonly property bool useImperial: WM.shouldUseImperial(unitOverride, Qt.locale().name, country)
    readonly property string unitLetter: useImperial ? "F" : "C"
    readonly property string temperature: current ? String(useImperial ? current.temp_F : current.temp_C) : ""
    readonly property string temperatureLabel: temperature === "" ? "" : temperature + "°"
    readonly property string feels: current ? WM.formatTemp(useImperial ? current.FeelsLikeF : current.FeelsLikeC, useImperial) : ""
    readonly property string wind: current ? (useImperial ? (current.windspeedMiles + " mph") : (current.windspeedKmph + " km/h")) : ""
    readonly property string humidity: current ? (current.humidity + "%") : ""
    readonly property string condition: current && current.weatherDesc && current.weatherDesc[0] ? current.weatherDesc[0].value : ""
    readonly property string icon: current ? WM.currentIcon(current, "") : ""
    readonly property string locationName: {
        if (String(locationOverride || "").trim() !== "")
            return String(locationOverride).trim();
        if (area && area.areaName && area.areaName[0])
            return area.areaName[0].value;
        return "";
    }
    readonly property var forecastDays: {
        const days = report && report.weather ? report.weather : [];
        const out = [];
        for (let i = 0; i < days.length && out.length < 4; ++i) {
            out.push({
                date: days[i].date,
                label: WM.dayName(days[i].date, function (d) {
                    return Qt.formatDate(d, "ddd");
                }),
                max: WM.bareTempForDay(days[i], "max", useImperial),
                min: WM.bareTempForDay(days[i], "min", useImperial),
                icon: WM.dayIcon(days[i])
            });
        }
        return out;
    }

    function fresh() {
        return root.lastSuccess > 0 && Date.now() - root.lastSuccess < Math.max(1, root.refreshMinutes) * 60000 * 0.9;
    }
    function refresh(force) {
        if (!root.active)
            return;
        // The private preview shell must not hit the network.
        if (Quickshell.env("RICE_STAGE_PREVIEW") === "1") {
            root.loading = false;
            return;
        }
        if (forecastProc.running) {
            root.pending = true;
            return;
        }
        if (force !== true && root.fresh())
            return;
        root.pending = false;
        root.loading = true;
        root.error = "";
        forecastProc.command = ["/usr/bin/python3", Paths.helper("rice-weather"), String(locationOverride || "")];
        forecastProc.running = true;
    }

    function notify() {
        if (!current)
            return;
        const title = locationName ? "Weather · " + locationName : "Weather";
        const body = temperatureLabel + (condition ? "  " + condition : "") + (feels ? "\nFeels like " + feels : "") + (wind ? "\nWind " + wind : "") + (humidity ? "\nHumidity " + humidity : "");
        Quickshell.execDetached(["notify-send", "-a", "Weather", title, body]);
    }

    function scheduleRetry() {
        if (retries >= 3)
            return;
        retries++;
        retryTimer.restart();
    }

    onActiveChanged: {
        if (root.active) {
            retries = 0;
            root.refresh(false);
        } else {
            retryTimer.stop();
            root.pending = false;
            if (forecastProc.running)
                forecastProc.running = false;
        }
    }

    property Timer retryTimer: Timer {
        // Back off instead of hammering Python + curl every three seconds.
        interval: root.retries <= 1 ? 3000 : root.retries === 2 ? 15000 : 60000
        onTriggered: root.refresh(true)
    }

    property Timer refreshTimer: Timer {
        interval: Math.max(1, root.refreshMinutes) * 60000
        running: root.active
        repeat: true
        triggeredOnStart: false
        onTriggered: root.refresh(false)
    }

    property Process forecastProc: Process {
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                root.loading = false;
                const raw = String(text || "").trim();
                if (!raw) {
                    if (root.active) {
                        root.error = "Weather unavailable";
                        root.scheduleRetry();
                    }
                    return;
                }
                try {
                    root.report = JSON.parse(raw);
                    root.error = "";
                    root.retries = 0;
                    root.lastSuccess = Date.now();
                } catch (e) {
                    if (root.active) {
                        root.error = "Weather unavailable";
                        root.scheduleRetry();
                    }
                }
            }
        }
        onExited: function (code) {
            root.loading = false;
            if (code !== 0) {
                if (root.active) {
                    root.error = "Weather unavailable";
                    root.scheduleRetry();
                }
                return;
            }
            if (root.pending && root.active) {
                root.pending = false;
                root.refresh(true);
            }
        }
    }
}
