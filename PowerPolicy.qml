import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "PowerPolicyLogic.js" as Policy

Item {
    id: root
    property var settings
    readonly property var battery: UPower.displayDevice
    readonly property bool ready: !!battery && battery.ready
    readonly property real percentage: ready ? battery.percentage : 1
    readonly property bool onBattery: UPower.onBattery
    property var policyState: Policy.initial()

    function update(profileChanged) {
        if (Quickshell.env("RICE_STAGE_PREVIEW") === "1" || !settings) return;
        const result = Policy.step(policyState, {
            enabled: settings.data.power_auto_low_battery === true,
            ready: ready, onBattery: onBattery, percentage: percentage,
            profile: PowerProfiles.profile, saver: PowerProfile.PowerSaver,
            profileChanged: profileChanged === true
        });
        // Publish the expected acknowledgement before issuing the D-Bus write.
        policyState = result.state;
        if (result.request !== null) {
            acknowledgement.restart();
            PowerProfiles.profile = result.request;
        }
        if (policyState.pending === null) acknowledgement.stop();
    }
    Timer {
        id: acknowledgement
        interval: 5000
        onTriggered: {
            // An unacknowledged request must not own a later manual profile.
            root.policyState = Object.assign({}, root.policyState, { pending: null, automatic: false });
            console.warn("Automatic battery power-profile request was not acknowledged");
        }
    }
    Component.onCompleted: update(false)
    onReadyChanged: update(false)
    onPercentageChanged: update(false)
    onOnBatteryChanged: update(false)
    Connections { target: root.settings; function onDataChanged() { root.update(false); } }
    Connections { target: PowerProfiles; function onProfileChanged() { root.update(true); } }
}
