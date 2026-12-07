pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var colors: ({})
    property var preferences: SettingsStore.data
    property var luma: null
    readonly property string configRoot: Paths.config
    property color bg: colors.bg || "#1a1b26"
    property color panel: colors.panel || "#1f2335"
    property color surface: colors.surface || "#24283b"
    property color surfaceHi: colors.surfaceHi || "#292e42"
    property color border: colors.border || "#414868"
    property color text: colors.text || "#c0caf5"
    property color subtext: colors.subtext || "#a9b1d6"
    property color faint: colors.faint || "#929bbb"
    property color accent: colors.accent || "#7aa2f7"
    property color highlight: colors.highlight || "#e6b66b"
    property color green: colors.green || "#9ece6a"
    property color yellow: colors.yellow || "#e0af68"
    property color red: colors.red || "#f7768e"
    property color selected: colors.selected || "#303e61"
    property color hover: colors.hover || "#2c334b"
    property color tertiary: colors.tertiary || "#bb9af7"
    property color secondary: colors.secondary || "#bdc7dc"
    property bool isLight: false
    readonly property color hairline: Qt.rgba(text.r, text.g, text.b, isLight ? 0.10 : 0.14)
    readonly property color hairlineStrong: Qt.rgba(text.r, text.g, text.b, isLight ? 0.18 : 0.16)
    readonly property color control: Qt.rgba(text.r, text.g, text.b, isLight ? 0.06 : 0.045)
    readonly property color controlHover: Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.12 : 0.10)
    readonly property color controlActive: Qt.rgba(accent.r, accent.g, accent.b, isLight ? 0.19 : 0.14)
    readonly property color scrim: isLight ? "#66000000" : "#74000000"
    readonly property real panelAlpha: Math.max(0.35, Math.min(0.95, Number(preferences.panel_opacity === undefined ? 0.82 : preferences.panel_opacity)))
    readonly property color card: Qt.rgba(panel.r, panel.g, panel.b, isLight ? 0.985 : 0.97)
    property string font: preferences.ui_font_family || "Noto Sans"
    property string mono: preferences.mono_font_family || "JetBrainsMono Nerd Font"
    property string calendarStyle: preferences.calendar_style || "month"
    property string calendarTheme: preferences.calendar_theme || "filled"
    property string calendarWeekStart: preferences.calendar_week_start || "monday"
    // One linked radius keeps windows, the bar, drawers, bar dialogs and Stage
    // at the same corner size. Turning the link off separates window rounding
    // from the interface radius.
    readonly property bool radiusLinked: preferences.link_rounding !== false
    readonly property int linkedRadius: {
        const value = Number(preferences.rounding);
        return isFinite(value) ? Math.max(0, Math.min(32, Math.round(value))) : 10;
    }
    readonly property int interfaceRadius: {
        const value = Number(preferences.ui_radius);
        return isFinite(value) ? Math.max(0, Math.min(32, Math.round(value))) : 12;
    }
    readonly property int windowRadius: radiusLinked ? linkedRadius : interfaceRadius
    readonly property string barHoverStyle: preferences.bar_hover_style || "soft"
    function barHoverFill(style) {
        if (style === "soft")
            return ink(0.08);
        if (style === "accent" || style === "pill")
            return accentFill(0.12);
        if (style === "glow")
            return accentFill(0.09);
        return "transparent";
    }
    readonly property int radius: windowRadius
    readonly property int smallRadius: Math.min(8, windowRadius)
    readonly property int rowHeight: 34
    readonly property int controlHeight: 32
    readonly property int typeTiny: 7
    readonly property int typeNano: 8
    readonly property int typeMicro: 9
    readonly property int typeCaption: 10
    readonly property int typeSmall: 11
    readonly property int typeCompact: 12
    readonly property int typeBody: 13
    readonly property int typeLabel: 14
    readonly property int typeLarge: 15
    readonly property int typeSubtitle: 16
    readonly property int typeHeading: 17
    readonly property int typeSection: 18
    readonly property int typeTitle: 20
    readonly property int typeHero: 22
    readonly property int typeDisplay: 24
    readonly property int typeDisplayLarge: 26
    readonly property int typeGlyph: 28
    readonly property int typeGlyphLarge: 36
    readonly property int typeGlyphXL: 38
    readonly property int typeGlyphHuge: 46
    function surfaceFill(alpha) {
        return Qt.rgba(panel.r, panel.g, panel.b, Math.max(0, Math.min(1, alpha)));
    }
    function ink(alpha) {
        return Qt.rgba(text.r, text.g, text.b, Math.max(0, Math.min(1, alpha)));
    }
    function accentFill(alpha) {
        return Qt.rgba(accent.r, accent.g, accent.b, Math.max(0, Math.min(1, alpha)));
    }
    function luminance(c) {
        const channel = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
    }
    function contrastRatio(a, b) {
        const la = luminance(a), lb = luminance(b);
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
    }
    function mix(a, b, amount) {
        const t = Math.max(0, Math.min(1, amount));
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }
    function ensureContrast(foreground, background, ratio) {
        const target = luminance(background) > 0.5 ? Qt.rgba(0, 0, 0, 1) : Qt.rgba(1, 1, 1, 1);
        let result = foreground;
        for (let i = 0; i < 30 && contrastRatio(result, background) < ratio; i++)
            result = mix(result, target, 0.08);
        return result;
    }
    // Wallpaper-tinted bar ink that keeps a readable contrast against the bar surface.
    function barText(background) {
        return ensureContrast(mix(text, accent, 0.10), background, 4.5);
    }
    function barSubtext(background) {
        return ensureContrast(mix(subtext, accent, 0.14), background, 3.0);
    }
    function barAccent(background) {
        return ensureContrast(highlight, background, 3.0);
    }
    function barBorder(background) {
        return ensureContrast(mix(border, accent, 0.12), background, 1.25);
    }
    // Coarse wallpaper luminance sampling (0..1) emitted by rice-theme.
    function lumaAt(nx, ny) {
        if (!luma || !luma.grid || !luma.w || !luma.h)
            return -1;
        const x = Math.max(0, Math.min(luma.w - 1, Math.floor(nx * luma.w)));
        const y = Math.max(0, Math.min(luma.h - 1, Math.floor(ny * luma.h)));
        return luma.grid[y * luma.w + x] / 255;
    }
    function lumaRegion(nx, ny, nw, nh) {
        if (!luma || !luma.grid || !luma.w || !luma.h)
            return -1;
        const x0 = Math.max(0, Math.floor(nx * luma.w));
        const y0 = Math.max(0, Math.floor(ny * luma.h));
        const x1 = Math.min(luma.w, Math.max(x0 + 1, Math.ceil((nx + nw) * luma.w)));
        const y1 = Math.min(luma.h, Math.max(y0 + 1, Math.ceil((ny + nh) * luma.h)));
        let sum = 0, count = 0;
        for (let y = y0; y < y1; y++)
            for (let x = x0; x < x1; x++) {
                sum += luma.grid[y * luma.w + x];
                count++;
            }
        return count ? sum / count / 255 : -1;
    }
    function lumaBusy() {
        return luma && luma.busy !== undefined ? Number(luma.busy) : 0;
    }
    FileView {
        path: root.configRoot + "/rice/theme/palette.json"
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const value = JSON.parse(text());
                root.colors = value.roles;
                root.isLight = value.mode === "light";
                root.luma = value.luma || null;
            } catch (e) {}
        }
    }
}
