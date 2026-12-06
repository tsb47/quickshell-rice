pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris

// Read-only desktop service state shared by every bar and popup. One tracker
// and one set of bindings instead of one copy per monitor.
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sinkMuted: !!(root.sink && root.sink.audio && root.sink.audio.muted)
    readonly property int volume: root.sink && root.sink.audio ? Math.round(root.sink.audio.volume * 100) : 0

    readonly property var devices: Networking.devices ? Networking.devices.values : []
    readonly property var wifi: root.devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: root.devices.find(d => d.type === DeviceType.Wired && d.connected) || null
    readonly property var activeWifi: root.wifi && root.wifi.networks ? root.wifi.networks.values.find(n => n.connected) || null : null
    readonly property int bluetoothCount: Bluetooth.devices ? Bluetooth.devices.values.filter(d => d.connected).length : 0

    readonly property var battery: UPower.displayDevice
    readonly property bool batteryReady: !!(root.battery && root.battery.ready && root.battery.isPresent)
    readonly property int batteryPct: root.batteryReady ? Math.round(root.battery.percentage * 100) : 0
    readonly property bool charging: root.batteryReady && (root.battery.state === UPowerDeviceState.Charging || root.battery.state === UPowerDeviceState.FullyCharged)

    readonly property var player: Mpris.players ? Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Playing) || Mpris.players.values[0] || null : null
}
