pragma Singleton
import Quickshell

Singleton {
    property bool enabled: true
    property real scale: 1
    function duration(ms) {
        return enabled ? Math.round(ms * scale) : 0;
    }
}
