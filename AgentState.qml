pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || "/home/tom"
    readonly property string helper: home + "/.local/bin/rice-agent"
    readonly property string usagePath: (Quickshell.env("XDG_STATE_HOME") || home + "/.local/state") + "/rice/agents/usage/opencode.json"
    readonly property string crashPath: "/run/rice-agent/crashes.json"

    property var config: ({})
    property var usage: ({})
    property var crashes: []
    property var localModels: []
    property bool busy: false

    readonly property string defaultAgent: String(config.agent_default || "opencode")
    readonly property bool hasUsage: usage.hasUsage === true
    readonly property var today: usage.today || ({})
    readonly property var week: usage.week || ({})
    readonly property var allTime: usage.allTime || ({})
    readonly property var providers: usage.providers || []
    readonly property var limits: usage.limits || []
    readonly property bool goRequired: usage.goRequired === true
    readonly property bool limitsStale: usage.limitsStale === true
    readonly property string limitsStatus: String(usage.usageStatusText || "")
    readonly property string authHelp: String(usage.authHelpText || "")
    readonly property string updatedAt: String(usage.updatedAt || "")

    function money(value) {
        const n = Number(value || 0);
        return n < 0.01 ? "$" + n.toFixed(3) : "$" + n.toFixed(2);
    }

    function tokens(value) {
        const n = Number(value || 0);
        if (n >= 1e9) return (n / 1e9).toFixed(1) + "B";
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M";
        if (n >= 1e3) return (n / 1e3).toFixed(1) + "K";
        return String(Math.round(n));
    }

    function percent(value) {
        return Math.round(Math.max(0, Math.min(1, Number(value || 0))) * 100) + "%";
    }

    function refreshUsage(force) {
        if (usageProc.running) return;
        busy = true;
        usageProc.command = [helper, "usage"];
        if (force === true) usageProc.command = usageProc.command.concat(["--force"]);
        usageProc.running = true;
        if (!modelsProc.running) modelsProc.running = true;
        crashFile.reload();
    }

    function launch() {
        Quickshell.execDetached([helper, "launch"]);
    }

    function prompt(text) {
        const value = String(text || "").trim();
        if (value === "") return;
        Quickshell.execDetached([helper, "prompt", value]);
    }

    function launchLocal(model) {
        Quickshell.execDetached([helper, "launch", "--local-model", String(model)]);
    }

    function setDefault(agent) {
        Quickshell.execDetached([helper, "default", String(agent)]);
    }

    function diagnose(pid) {
        Quickshell.execDetached([helper, "crash", String(pid)]);
    }

    function openInstructions() {
        Quickshell.execDetached([helper, "instructions", "--edit"]);
    }

    function refreshModels() {
        if (!modelsProc.running) modelsProc.running = true;
    }

    function refreshCrashes() {
        crashFile.reload();
    }

    FileView {
        id: configFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || root.home + "/.config") + "/rice/look.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.config = JSON.parse(text()) || ({}); }
            catch (e) { root.config = ({}); }
        }
    }

    FileView {
        id: usageFile
        path: root.usagePath
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.usage = JSON.parse(text()) || ({}); }
            catch (e) { root.usage = ({}); }
        }
        onLoadFailed: root.usage = ({})
    }

    FileView {
        id: crashFile
        path: root.crashPath
        watchChanges: false
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const value = JSON.parse(text());
                root.crashes = Array.isArray(value) ? value : [];
            } catch (e) { root.crashes = []; }
        }
        onLoadFailed: root.crashes = []
    }

    Process {
        id: usageProc
        command: [root.helper, "usage"]
        onExited: {
            root.busy = false;
            usageFile.reload();
        }
        stderr: StdioCollector { waitForEnd: true }
    }

    Process {
        id: modelsProc
        command: [root.helper, "models", "--json"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    root.localModels = Array.isArray(value) ? value : [];
                } catch (e) { root.localModels = []; }
            }
        }
    }

    Component.onCompleted: refreshCrashes()
    Timer {
        id: warmUp
        interval: 2500
        running: true
        onTriggered: { root.refreshModels(); if (!root.hasUsage) root.refreshUsage(false); }
    }
}
