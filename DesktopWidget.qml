import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import "."

Rectangle {
    id: root
    property var widget
    property var stats
    property date now: new Date()
    property bool editing: false
    property bool awake: true
    property bool hiddenBehindFullscreen: false
    readonly property var options: widget.settings || ({})
    readonly property real fontScale: options.fontScale || 1
    readonly property bool autoStyle: options.autoStyle === true
    readonly property string ryokuId: options.ryokuId || ""
    readonly property bool playerSurface: widget && widget.type === "ryoku" && ryokuId === "native-musicwidget"
    readonly property bool calendarSurface: widget && widget.type === "ryoku" && ryokuId === "native-calendarwidget"
    readonly property bool glass: !autoStyle && options.background === "transparent" && !playerSurface && !calendarSurface
    readonly property bool musicIdle: playerSurface && (!root.player || !root.player.trackTitle)
    // ---- Wallpaper-aware adaptive styling ----------------------------------
    // The palette gives harmonised roles; the luminance grid emitted by
    // rice-theme tells us how bright and busy the actual wallpaper is behind
    // this widget. Blend both so content stays legible and colour-coherent.
    readonly property real autoStrength: Math.max(0, Math.min(1, options.autoStrength === undefined ? 0.8 : Number(options.autoStrength)))
    readonly property color sourceTint: Theme.colors.source || Theme.accent
    readonly property color base: root.autoStyle ? Theme.panel : Theme.surface
    readonly property color tintedBase: Theme.mix(base, sourceTint, 0.03 + 0.06 * autoStrength)
    // Wallpaper luminance under this widget (0..1), sampled from the grid.
    readonly property real wallpaperLuma: {
        const tile = root.parent;
        const canvas = tile ? tile.parent : null;
        if (canvas && canvas.width > 0 && canvas.height > 0) {
            const nw = root.width / canvas.width, nh = root.height / canvas.height;
            const nx = (tile.x + root.width / 2) / canvas.width - nw / 2;
            const ny = (tile.y + root.height / 2) / canvas.height - nh / 2;
            const sampled = Theme.lumaRegion(nx, ny, nw, nh);
            if (sampled >= 0)
                return sampled;
        }
        return Theme.luminance(Theme.bg);
    }
    readonly property real wallpaperBusy: Theme.lumaBusy()
    // Hedge slightly toward mid-grey so an out-of-date sample can't hurt legibility.
    readonly property real backdropLuma: Math.max(0, Math.min(1, wallpaperLuma * 0.85 + 0.5 * 0.15))
    readonly property color sampleBackdrop: Qt.rgba(backdropLuma, backdropLuma, backdropLuma, 1)
    readonly property bool surfaceDark: Theme.luminance(tintedBase) < 0.5
    readonly property color worstBackdrop: surfaceDark ? Qt.rgba(1, 1, 1, 1) : Qt.rgba(0, 0, 0, 1)
    function blendOver(fg, alpha, bg) {
        const a = Math.max(0, Math.min(1, alpha));
        return Qt.rgba(fg.r * a + bg.r * (1 - a), fg.g * a + bg.g * (1 - a), fg.b * a + bg.b * (1 - a), 1);
    }
    function contrastDeficit(fg, bg, target) {
        return Math.max(0, Math.min(1, (target - Theme.contrastRatio(fg, bg)) / target));
    }
    readonly property real requestedAlpha: options.opacity === undefined ? 0.9 : Number(options.opacity)
    readonly property real baseSurfaceAlpha: root.autoStyle ? 0.88 : Math.max(0.42, Math.min(0.92, root.requestedAlpha * (0.55 + 0.45 * Theme.panelAlpha / 0.72)))
    readonly property real sampleDeficit: contrastDeficit(Theme.text, blendOver(tintedBase, baseSurfaceAlpha, sampleBackdrop), 7.0)
    readonly property real worstDeficit: contrastDeficit(Theme.text, blendOver(tintedBase, baseSurfaceAlpha, worstBackdrop), 4.5)
    readonly property real lumaDelta: Math.abs(backdropLuma - Theme.luminance(tintedBase))
    readonly property real adaptiveLift: Math.max(0, Math.min(1, (0.62 * sampleDeficit + 0.28 * worstDeficit + 0.60 * lumaDelta + 0.18 * wallpaperBusy) * autoStrength))
    readonly property real glassCeiling: Math.min(0.93, baseSurfaceAlpha + 0.16 + Theme.panelAlpha * 0.08)
    readonly property real glassAlpha: Math.max(0.42, Math.min(0.93, baseSurfaceAlpha + (glassCeiling - baseSurfaceAlpha) * adaptiveLift))
    readonly property real playerAlpha: Math.max(0.58, Math.min(0.92, glassAlpha - 0.04))
    readonly property color effectiveSurface: blendOver(tintedBase, glassAlpha, sampleBackdrop)
    readonly property real contentStrength: Math.max(0.18, Math.min(1, 0.22 + (sampleDeficit * 0.55 + lumaDelta * 0.35 + wallpaperBusy * 0.25) * autoStrength))
    readonly property color inkColor: Theme.ensureContrast(Theme.mix(Theme.text, sourceTint, 0.04 + 0.04 * contentStrength), effectiveSurface, 7.0)
    readonly property color subInkColor: Theme.ensureContrast(Theme.mix(Theme.subtext, sourceTint, 0.08), effectiveSurface, 4.5)
    readonly property color accentInkColor: Theme.ensureContrast(Theme.accent, effectiveSurface, 4.5)
    readonly property color secondaryInkColor: Theme.ensureContrast(Theme.mix(Theme.secondary, sourceTint, 0.06), effectiveSurface, 4.5)
    readonly property color tertiaryInkColor: Theme.ensureContrast(Theme.mix(Theme.tertiary, sourceTint, 0.06), effectiveSurface, 4.5)
    readonly property color borderInkColor: Theme.ensureContrast(Theme.mix(Theme.border, sourceTint, 0.30 + 0.20 * contentStrength), effectiveSurface, 1.6)
    function hex(color) {
        function channel(value) {
            return Math.round(value * 255).toString(16).padStart(2, "0");
        }
        return "#" + channel(color.r) + channel(color.g) + channel(color.b);
    }
    readonly property var faceProperties: {
        if (!widget || widget.type !== "ryoku")
            return ({});
        const ink = hex(inkColor);
        const accent = hex(accentInkColor);
        const secondary = hex(secondaryInkColor);
        const tertiary = hex(tertiaryInkColor);
        if (ryokuId === "native-dayprogresswidget")
            return ({
                    inkColorA: ink,
                    accentColorA: accent
                });
        if (ryokuId === "native-musicwidget")
            return ({
                    inkColorA: ink,
                    accentColorA: accent
                });
        if (ryokuId === "native-calendarwidget")
            return ({
                    style: "paper",
                    inkColorA: ink,
                    accentColorA: accent
                });
        if (ryokuId === "native-statswidget")
            return ({
                    inkColorA: ink,
                    accentColorA: accent,
                    secondaryColorA: secondary,
                    tertiaryColorA: tertiary
                });
        return ({});
    }
    readonly property date date: options.zone === "utc" ? new Date(now.getTime() + now.getTimezoneOffset() * 60000) : now
    readonly property var battery: UPower.displayDevice
    readonly property var player: Mpris.players ? Mpris.players.values.find(p => p.playbackState === MprisPlaybackState.Playing) || Mpris.players.values[0] || null : null
    radius: Theme.radius
    color: root.autoStyle ? Qt.rgba(tintedBase.r, tintedBase.g, tintedBase.b, root.glassAlpha) : root.glass ? Qt.rgba(tintedBase.r, tintedBase.g, tintedBase.b, root.glassAlpha) : options.background === "transparent" ? "transparent" : Qt.rgba(tintedBase.r, tintedBase.g, tintedBase.b, options.opacity === undefined ? .9 : options.opacity)
    border.width: (root.autoStyle || root.glass || options.background !== "transparent") ? 1 : 0
    border.color: root.autoStyle ? Qt.rgba(root.accentInkColor.r, root.accentInkColor.g, root.accentInkColor.b, 0.16 + 0.34 * root.contentStrength) : root.glass ? Qt.rgba(root.borderInkColor.r, root.borderInkColor.g, root.borderInkColor.b, 0.30 + 0.40 * root.contentStrength) : root.borderInkColor
    clip: true
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root.autoStyle
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(root.accentInkColor.r, root.accentInkColor.g, root.accentInkColor.b, 0.05 + 0.11 * root.contentStrength)
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        visible: root.glass
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(root.inkColor.r, root.inkColor.g, root.inkColor.b, (Theme.isLight ? 0.045 : 0.035) * (0.8 + root.contentStrength))
            }
            GradientStop {
                position: 0.42
                color: "transparent"
            }
        }
    }
    Loader {
        id: ryokuLoader
        anchors.fill: parent
        anchors.margins: root.autoStyle || root.glass || root.options.background !== "transparent" ? (root.glass ? 11 : 8) : 0
        active: root.widget.type === "ryoku" && !root.musicIdle && !(root.playerSurface && root.hiddenBehindFullscreen)
        opacity: (root.calendarSurface || root.playerSurface) && !root.autoStyle ? Math.max(0.92, root.glassAlpha) : 1
        layer.enabled: root.widget.type === "ryoku" && root.autoStyle
        layer.effect: MultiEffect {
            colorizationColor: root.accentInkColor
            colorization: 0.08 + 0.14 * root.contentStrength
            saturation: 0.92
        }
        sourceComponent: Component {
            RyokuWidget {
                options: root.options
                awake: root.awake
                extraProperties: root.faceProperties
            }
        }
    }
    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10
        visible: root.widget.type === "clock" && root.options.style !== "analog"
        Text {
            width: parent.width
            horizontalAlignment: root.options.style === "stacked" ? Text.AlignHCenter : Text.AlignLeft
            text: Qt.formatDateTime(root.date, (root.options.format24 === false ? "h:mm" : "HH:mm") + (root.options.seconds ? ":ss" : "") + (root.options.format24 === false ? " AP" : ""))
            font.family: Theme.mono
            font.pixelSize: Math.min(root.width / 5, 42) * root.fontScale
            color: root.inkColor
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            horizontalAlignment: root.options.style === "stacked" ? Text.AlignHCenter : Text.AlignLeft
            visible: root.options.showDate !== false
            text: Qt.formatDateTime(root.date, "dddd, d MMMM")
            font.family: Theme.font
            font.pixelSize: (root.options.style === "stacked" ? 18 : 14) * root.fontScale
            color: root.subInkColor
            wrapMode: Text.WordWrap
        }
        SectionLabel {
            text: root.options.zone === "utc" ? "UTC" : "Local time"
        }
    }
    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10
        visible: root.widget.type === "system"
        Text {
            text: "System"
            font.family: Theme.font
            font.pixelSize: Theme.typeHeading * root.fontScale
            font.weight: Font.DemiBold
            color: root.inkColor
        }
        SectionLabel {
            text: "CPU    " + (root.stats.values.cpu === null ? "Measuring…" : Math.round(root.stats.values.cpu) + "%")
            font.pixelSize: Theme.typeBody * root.fontScale
        }
        SectionLabel {
            text: "RAM    " + root.stats.values.memoryUsed + " / " + root.stats.values.memoryTotal + " GiB"
            font.pixelSize: Theme.typeBody * root.fontScale
        }
        SectionLabel {
            visible: root.options.showStorage !== false
            text: "Disk     " + (root.stats.values.diskUsed || 0) + " / " + (root.stats.values.diskTotal || 0) + " GiB"
            font.pixelSize: Theme.typeBody * root.fontScale
        }
        SectionLabel {
            visible: root.options.showTemperature !== false && root.stats.values.temperature !== null
            text: "Temp   " + root.stats.values.temperature + " °C"
            font.pixelSize: Theme.typeBody * root.fontScale
        }
    }
    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12
        visible: root.widget.type === "battery"
        Text {
            text: "Battery"
            font.family: Theme.font
            font.pixelSize: Theme.typeSubtitle * root.fontScale
            color: root.subInkColor
        }
        Text {
            text: root.battery && root.battery.ready ? Math.round(root.battery.percentage * 100) + "%" : "—"
            font.family: Theme.mono
            font.pixelSize: Theme.typeGlyphLarge * root.fontScale
            color: root.inkColor
        }
        SectionLabel {
            text: UPower.onBattery ? "On battery" : "Plugged in"
        }
    }
    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10
        visible: root.widget.type === "note"
        Text {
            text: "Note"
            font.family: Theme.font
            font.pixelSize: Theme.typeLarge * root.fontScale
            font.weight: Font.DemiBold
            color: root.accentInkColor
        }
        Text {
            text: root.options.text || "Your note"
            textFormat: Text.PlainText
            width: parent.width
            wrapMode: Text.Wrap
            color: root.inkColor
            font.family: Theme.font
            font.pixelSize: Theme.typeLabel * root.fontScale
        }
    }
    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10
        visible: root.widget.type === "media"
        Text {
            text: root.player ? root.player.trackTitle || "Now playing" : "No media playing"
            width: parent.width
            elide: Text.ElideRight
            font.family: Theme.font
            font.pixelSize: Theme.typeSubtitle * root.fontScale
            font.weight: Font.DemiBold
            color: root.inkColor
        }
        SectionLabel {
            text: root.player ? root.player.trackArtist || "" : "Start a player to see it here."
            width: parent.width
            elide: Text.ElideRight
        }
        Row {
            spacing: 6
            enabled: !root.editing
            ActionButton {
                symbol: "left"
                tooltip: "Previous"
                enabled: !!root.player && root.player.canGoPrevious
                onClicked: root.player.previous()
            }
            ActionButton {
                text: "Play / pause"
                enabled: !!root.player && root.player.canTogglePlaying
                onClicked: root.player.togglePlaying()
            }
            ActionButton {
                symbol: "right"
                tooltip: "Next"
                enabled: !!root.player && root.player.canGoNext
                onClicked: root.player.next()
            }
        }
    }
    Loader {
        anchors.fill: parent
        anchors.margins: 14
        active: root.widget.type === "calendar"
        sourceComponent: Component {
            CalendarView {
                now: root.date
                interactive: !root.editing
                onDateActivated: day => {
                    if (!root.editing)
                        Quickshell.execDetached(["gnome-calendar", "--date", Qt.formatDateTime(day, "yyyy-MM-dd")]);
                }
                style: root.options.calendarStyle && root.options.calendarStyle !== "inherit" ? root.options.calendarStyle : Theme.calendarStyle
            }
        }
    }
    AnalogClock {
        visible: root.widget.type === "clock" && root.options.style === "analog"
        anchors.centerIn: parent
        width: Math.min(parent.width - 32, parent.height - 32)
        height: width
        now: root.date
        seconds: !!root.options.seconds
    }
    Rectangle {
        visible: root.musicIdle
        anchors.fill: parent
        radius: Theme.radius
        color: Qt.rgba(root.tintedBase.r, root.tintedBase.g, root.tintedBase.b, root.playerAlpha)
        border.width: 1
        border.color: root.borderInkColor
        Row {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 44
                radius: 22
                color: Qt.rgba(root.accentInkColor.r, root.accentInkColor.g, root.accentInkColor.b, 0.16)
                Text {
                    anchors.centerIn: parent
                    text: "\uf001"
                    font.family: Theme.mono
                    font.pixelSize: Theme.typeTitle
                    color: Theme.accent
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Text {
                    text: "Nothing playing"
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLabel
                    font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    text: "Play a track to expand"
                    font.family: Theme.font
                    font.pixelSize: Theme.typeSmall
                    color: Theme.subtext
                }
            }
        }
    }
}
