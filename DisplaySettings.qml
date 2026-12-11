import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "ScreenLayout.js" as Layout
import "."

Flickable {
    id: root
    property var settings: null
    property var monitors: []
    property var layout: []
    property string output: ""
    property string referenceOutput: ""
    property string message: ""
    property bool failed: false
    property bool dirty: false
    property bool pending: false
    property real expires: 0
    property int seconds: 0
    property bool refreshQueued: false
    property int pendingNightlightTemperature: 3500
    property var profiles: []
    property string profileName: ""
    property string selectedProfile: ""
    onOutputChanged: if (referenceOutput === output || !referenceOutput)
        referenceOutput = (layout.find(s => s.output !== output) || {}).output || ""
    readonly property var selected: layout.find(m => m.output === output) || null
    readonly property var monitor: monitors.find(m => m.name === output) || null
    readonly property var extent: Layout.bounds(layout)
    readonly property bool busy: operation.running || listing.running || profileProcess.running
    readonly property string helper: Quickshell.env("RICE_DISPLAY_HELPER") || Paths.helper("rice-display")
    clip: true
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    Controls.ScrollBar.vertical: Controls.ScrollBar {
        active: true
    }

    function refresh() {
        if (listing.running || operation.running) {
            refreshQueued = true;
            return;
        }
        refreshQueued = false;
        listing.running = true;
        if (!status.running)
            status.running = true;
    }
    function patch(values) {
        if (!selected || pending || busy)
            return;
        layout = layout.map(s => s.output === output ? Object.assign({}, s, values) : s);
        dirty = true;
    }
    function position(direction) {
        const reference = layout.find(s => s.output === referenceOutput);
        if (selected && reference)
            patch(Layout.beside(selected, reference, direction));
    }
    readonly property bool mirrored: layout.some(s => !!s.mirror)
    function mirrorToSelected() {
        if (!selected)
            return;
        const source = selected.output;
        layout = layout.map(s => {
            const next = Object.assign({}, s);
            if (s.output === source) {
                delete next.mirror;
            } else {
                next.x = 0;
                next.y = 0;
                next.mirror = source;
            }
            return next;
        });
        dirty = true;
    }
    function clearMirror() {
        layout = Layout.arrange(layout.map(s => {
            const next = Object.assign({}, s);
            delete next.mirror;
            return next;
        }), false);
        dirty = true;
    }
    function action(name) {
        if (busy)
            return;
        failed = false;
        operation.command = ["python3", helper, name];
        if (name === "apply-layout")
            operation.command = operation.command.concat([JSON.stringify(layout)]);
        operation.running = true;
    }
    function sessionAction(name) {
        if (busy)
            return;
        failed = false;
        operation.command = ["python3", helper, name];
        if (name === "session-disable")
            operation.command.push(output);
        operation.running = true;
    }
    function profileAction(action, name) {
        if (profileProcess.running)
            return;
        profileProcess.action = action;
        profileProcess.command = ["python3", helper, action];
        if (name !== undefined)
            profileProcess.command = profileProcess.command.concat([name]);
        profileProcess.running = true;
    }
    Component.onCompleted: {
        refresh();
        profileAction("profile-list");
    }
    Process {
        id: profileProcess
        property string action: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        root.failed = true;
                        root.message = result.message;
                        return;
                    }
                    if (result.profiles) {
                        root.profiles = result.profiles;
                        if (!root.profiles.includes(root.selectedProfile))
                            root.selectedProfile = root.profiles[0] || "";
                    }
                    if (result.layout) {
                        root.layout = result.layout;
                        root.dirty = true;
                    }
                    if (result.message) {
                        root.message = result.message;
                        root.failed = false;
                    }
                } catch (error) {
                    root.failed = true;
                    root.message = "Could not read screen profiles";
                }
            }
        }
        onExited: {
            if (action === "profile-save")
                root.profileAction("profile-list");
            if (root.refreshQueued)
                settle.restart();
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "configreloaded"].indexOf(event.name) >= 0)
                settle.restart();
        }
    }
    Timer {
        id: settle
        interval: 400
        onTriggered: root.refresh()
    }
    Process {
        id: listing
        command: ["python3", root.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text);
                    if (!Array.isArray(all))
                        throw new Error(all.message || "Could not read screens");
                    const active = all.filter(m => !m.disabled);
                    const changed = root.monitors.map(m => m.name + ":" + m.serial).sort().join("|") !== active.map(m => m.name + ":" + m.serial).sort().join("|");
                    root.monitors = active;
                    if (!root.dirty || changed) {
                        if (changed && root.dirty)
                            root.message = "Connected screens changed; the draft was refreshed to match them.";
                        root.layout = active.map(Layout.fromMonitor);
                        root.dirty = false;
                    }
                    if (!root.layout.some(s => s.output === root.output))
                        root.output = root.layout.length ? root.layout[0].output : "";
                    if (!root.layout.some(s => s.output === root.referenceOutput && s.output !== root.output))
                        root.referenceOutput = (root.layout.find(s => s.output !== root.output) || {}).output || "";
                } catch (error) {
                    root.failed = true;
                    root.message = String(error);
                }
            }
        }
        onExited: if (root.refreshQueued)
            settle.restart()
    }
    Process {
        id: operation
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    root.failed = !result.ok;
                    root.message = result.message || "";
                    if (result.ok)
                        root.dirty = false;
                } catch (error) {
                    root.failed = true;
                    root.message = "Display operation failed. Refresh to check the current layout.";
                }
            }
        }
        onExited: root.refresh()
    }
    Process {
        id: status
        command: ["python3", root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (value.ok === false)
                        throw new Error(value.message);
                    const wasPending = root.pending;
                    root.expires = value.expires || 0;
                    root.pending = root.expires > 0;
                    root.seconds = Math.max(0, Math.ceil(root.expires - Date.now() / 1000));
                    if (wasPending && !root.pending) {
                        root.dirty = false;
                        settle.restart();
                    }
                } catch (error) {
                    root.failed = true;
                    root.message = "Could not read display recovery status: " + error;
                }
            }
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.pending
        onTriggered: if (!status.running)
            status.running = true
    }
    Timer {
        id: nightlightTimer
        interval: 350
        onTriggered: Quickshell.execDetached([Paths.helper("rice-nightlight"), "apply", "--temperature", String(root.pendingNightlightTemperature)])
    }
    Column {
        id: body
        width: parent.width - 14
        spacing: 14
        Text {
            text: "Screen setup"
            font.family: Theme.font
            font.pixelSize: Theme.typeTitle
            color: Theme.text
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.monitors.length + " connected screen" + (root.monitors.length === 1 ? "" : "s") + " · Positions use logical pixels, including scale and rotation."
        }
        Row {
            spacing: 8
            ActionButton {
                text: "Refresh"
                enabled: !root.busy
                onClicked: root.refresh()
            }
            ActionButton {
                text: "Side by side"
                enabled: !root.busy && !root.pending && root.layout.length > 1
                onClicked: {
                    root.clearMirror();
                    root.layout = Layout.arrange(root.layout, false);
                    root.dirty = true;
                }
            }
            ActionButton {
                text: "Stack vertically"
                enabled: !root.busy && !root.pending && root.layout.length > 1
                onClicked: {
                    root.clearMirror();
                    root.layout = Layout.arrange(root.layout, true);
                    root.dirty = true;
                }
            }
            ActionButton {
                text: "Mirror others"
                enabled: !!root.selected && !root.busy && !root.pending && root.layout.length > 1 && !root.mirrored
                onClicked: root.mirrorToSelected()
            }
            ActionButton {
                text: "Stop mirroring"
                visible: root.mirrored
                enabled: !root.busy && !root.pending
                onClicked: root.clearMirror()
            }
        }
        Rectangle {
            id: map
            width: parent.width
            height: 170
            color: Theme.surface
            radius: Theme.smallRadius
            border.width: 1
            border.color: Theme.border
            readonly property real factor: Math.min((width - 32) / Math.max(1, root.extent.width), (height - 32) / Math.max(1, root.extent.height))
            Repeater {
                model: root.layout
                Rectangle {
                    required property var modelData
                    readonly property var size: Layout.dimensions(modelData)
                    x: 16 + (modelData.x - root.extent.x) * map.factor
                    y: 16 + (modelData.y - root.extent.y) * map.factor
                    width: Math.max(20, size.width * map.factor)
                    height: Math.max(20, size.height * map.factor)
                    color: Theme.panel
                    radius: 4
                    border.width: modelData.output === root.output ? 2 : 1
                    border.color: modelData.output === root.output ? Theme.text : Theme.border
                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 8
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: parent.modelData.output
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: Theme.typeCompact
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.output = parent.modelData.output
                        cursorShape: Qt.PointingHandCursor
                    }
                }
            }
        }
        Choice {
            width: parent.width
            value: root.output
            choices: root.monitors.map(m => ({
                        label: m.name + " · " + (m.model || m.description || "Display"),
                        value: m.name
                    }))
            onChosen: value => root.output = value
        }
        Column {
            width: parent.width
            spacing: 12
            enabled: !!root.selected && !root.busy && !root.pending
            SectionLabel {
                text: "Resolution and refresh rate"
            }
            Choice {
                width: Math.min(340, parent.width)
                value: root.selected ? root.selected.mode : ""
                choices: root.monitor ? root.monitor.availableModes.map(m => ({
                            label: m,
                            value: m
                        })) : []
                onChosen: value => root.patch({
                        mode: value
                    })
            }
            SettingSlider {
                width: parent.width
                label: "Scale"
                from: 50
                to: 300
                step: 5
                value: root.selected ? root.selected.scale * 100 : 100
                unit: "%"
                onChanged: value => root.patch({
                        scale: value / 100
                    })
            }
            Choice {
                value: root.selected ? root.selected.transform : 0
                choices: [
                    {
                        label: "Landscape",
                        value: 0
                    },
                    {
                        label: "Portrait 90°",
                        value: 1
                    },
                    {
                        label: "Inverted",
                        value: 2
                    },
                    {
                        label: "Portrait 270°",
                        value: 3
                    }
                ]
                onChosen: value => root.patch({
                        transform: value
                    })
            }
            SectionLabel {
                visible: !!root.selected && !!root.selected.mirror
                text: "Mirroring " + (root.selected ? root.selected.mirror : "")
            }
            SectionLabel {
                text: "Position · X / Y in logical pixels"
            }
            Row {
                spacing: 8
                Field {
                    id: fieldX
                    width: 100
                    validator: IntValidator {
                        bottom: -32000
                        top: 32000
                    }
                    Accessible.name: "Display X position"
                    text: root.selected ? String(root.selected.x) : "0"
                    onEditingFinished: {
                        if (acceptableInput)
                            root.patch({
                                x: Number(text)
                            });
                        fieldX.text = root.selected ? String(root.selected.x) : "0";
                    }
                    onActiveFocusChanged: if (!activeFocus)
                        fieldX.text = root.selected ? String(root.selected.x) : "0"
                    Connections {
                        target: root
                        function onSelectedChanged() {
                            if (!fieldX.activeFocus)
                                fieldX.text = root.selected ? String(root.selected.x) : "0";
                        }
                    }
                }
                Field {
                    id: fieldY
                    width: 100
                    validator: IntValidator {
                        bottom: -32000
                        top: 32000
                    }
                    Accessible.name: "Display Y position"
                    text: root.selected ? String(root.selected.y) : "0"
                    onEditingFinished: {
                        if (acceptableInput)
                            root.patch({
                                y: Number(text)
                            });
                        fieldY.text = root.selected ? String(root.selected.y) : "0";
                    }
                    onActiveFocusChanged: if (!activeFocus)
                        fieldY.text = root.selected ? String(root.selected.y) : "0"
                    Connections {
                        target: root
                        function onSelectedChanged() {
                            if (!fieldY.activeFocus)
                                fieldY.text = root.selected ? String(root.selected.y) : "0";
                        }
                    }
                }
            }
            Choice {
                visible: root.layout.length > 1
                width: parent.width
                value: root.referenceOutput
                choices: root.layout.filter(s => s.output !== root.output).map(s => ({
                            label: "Place relative to " + s.output,
                            value: s.output
                        }))
                onChosen: value => root.referenceOutput = value
            }
            Flow {
                visible: root.layout.length > 1
                width: parent.width
                spacing: 6
                Repeater {
                    model: ["left", "right", "above", "below"]
                    ActionButton {
                        required property string modelData
                        text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                        enabled: root.referenceOutput !== root.output
                        onClicked: root.position(modelData)
                    }
                }
            }
        }
        Flow {
            width: parent.width
            spacing: 8
            ActionButton {
                text: root.busy ? "Working…" : "Test screen layout"
                primary: true
                enabled: root.dirty && !root.busy && !root.pending && root.layout.length > 0
                onClicked: root.action("apply-layout")
            }
            ActionButton {
                text: "Discard draft"
                enabled: root.dirty && !root.busy && !root.pending
                onClicked: {
                    root.dirty = false;
                    root.refresh();
                }
            }
            ActionButton {
                visible: root.pending
                text: "Keep · " + root.seconds + "s"
                primary: true
                enabled: !root.busy && root.seconds > 0
                onClicked: root.action("keep")
            }
            ActionButton {
                visible: root.pending
                text: "Revert now"
                enabled: !root.busy
                onClicked: root.action("revert")
            }
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            color: root.failed ? Theme.red : Theme.subtext
            text: root.message || "Choose a screen in the diagram, then set its position and scale. Keep saves the layout for these connectors; closing Settings does not cancel the rollback timer."
        }
        SectionLabel {
            text: "Session-only actions"
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Disable an output or keep only the laptop panel until the next config reload. These do not change the saved layout; use Restore session outputs to bring screens back immediately."
        }
        Flow {
            width: parent.width
            spacing: 8
            ActionButton {
                text: "Disable selected output"
                enabled: !!root.selected && !root.busy && !root.pending && root.layout.length > 1
                onClicked: root.sessionAction("session-disable")
            }
            ActionButton {
                text: "Laptop only"
                enabled: !root.busy && !root.pending && root.monitors.length > 1
                onClicked: root.sessionAction("session-laptop-only")
            }
            ActionButton {
                text: "Restore session outputs"
                enabled: !root.busy && !root.pending
                onClicked: root.sessionAction("session-restore")
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }
        Text {
            text: "Dock & screen profiles"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeSection
        }
        SectionLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Save a confirmed layout for this set of displays and ports. Loading a profile prepares a draft; Test and Keep applies it."
        }
        Row {
            spacing: 8
            width: parent.width
            Field {
                width: Math.max(120, parent.width - 190)
                placeholderText: "Profile name, e.g. Desk dock"
                Accessible.name: "Screen profile name"
                onTextChanged: root.profileName = text
            }
            ActionButton {
                text: "Save current layout"
                enabled: !!root.profileName.trim() && !root.dirty && !root.pending && !root.busy
                onClicked: root.profileAction("profile-save", root.profileName)
            }
        }
        Row {
            visible: root.profiles.length > 0
            spacing: 8
            width: parent.width
            Choice {
                width: Math.max(120, parent.width - 130)
                value: root.selectedProfile
                choices: root.profiles.map(name => ({
                            label: name,
                            value: name
                        }))
                onChosen: value => root.selectedProfile = value
            }
            ActionButton {
                text: "Load draft"
                enabled: !root.busy && !root.pending && !root.dirty && !!root.selectedProfile
                onClicked: root.profileAction("profile-load", root.selectedProfile)
            }
        }
        SettingToggle {
            width: parent.width
            label: "Reuse matching profiles when displays connect"
            value: root.settings && root.settings.data.display_auto_profiles === true
            onChanged: value => {
                if (root.settings)
                    root.settings.change("display_auto_profiles", value);
            }
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "When enabled, a saved profile is applied automatically after a monitor is connected or removed and the same set of displays and ports is present. Leave off if you prefer to choose profiles manually."
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }
        BrightnessControl {
            width: parent.width
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.border
        }
        SectionHeader {
            text: "Night light"
        }
        Row {
            width: parent.width
            spacing: 6
            Repeater {
                model: [
                    {
                        value: "off",
                        label: "Off"
                    },
                    {
                        value: "on",
                        label: "On"
                    },
                    {
                        value: "auto",
                        label: "Auto"
                    }
                ]
                ActionButton {
                    required property var modelData
                    width: (parent.width - 12) / 3
                    text: modelData.label
                    primary: root.settings && root.settings.data.nightlight_mode === modelData.value
                    onClicked: Quickshell.execDetached([Paths.helper("rice-nightlight"), "mode", modelData.value])
                }
            }
        }
        SettingSlider {
            width: parent.width
            label: "Warmth"
            value: root.settings ? root.settings.data.nightlight_temperature : 3500
            from: 1000
            to: 6500
            step: 100
            unit: "K"
            onChanged: value => {
                const temperature = Math.round(value);
                root.pendingNightlightTemperature = temperature;
                if (root.settings)
                    root.settings.change("nightlight_temperature", temperature);
                nightlightTimer.restart();
            }
        }
        BodyText {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "On applies the warm filter until you turn it off. Auto follows local sunset and sunrise, using the weather location, and the shell re-checks it every minute. Lower Kelvin values are warmer."
        }
    }
}
