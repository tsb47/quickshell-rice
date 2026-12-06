pragma Singleton
import QtQuick
import Quickshell

// One place for the XDG roots and the helper directory. Components used to
// carry their own `/home/<user>/.local/bin/...` fallbacks.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME") || "/home/tom"
    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string state: Quickshell.env("XDG_STATE_HOME") || home + "/.local/state"
    readonly property string cache: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string data: Quickshell.env("XDG_DATA_HOME") || home + "/.local/share"
    readonly property string bin: home + "/.local/bin"
    readonly property string shell: config + "/quickshell/rice"
    readonly property string rice: config + "/rice"
    function helper(name) {
        return root.bin + "/" + name;
    }
    function statePath(relative) {
        return root.state + "/rice/" + relative;
    }
    function configPath(relative) {
        return root.rice + "/" + relative;
    }
}
