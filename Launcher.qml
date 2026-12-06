import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "."
import "launcher/prefix.js" as Prefix

PanelWindow {
    id: root

    property var ui: null
    property var settings: null
    readonly property var look: settings ? settings.data : ({})
    readonly property bool open: ui ? ui.launcherOpen === true : false
    property bool surfaceShown: false
    property bool closing: false

    readonly property string launcherTheme: look.launcher_theme || "wallpaper"
    readonly property string style: look.launcher_style || "desktop"
    readonly property bool lightMode: launcherTheme === "light" || (launcherTheme === "wallpaper" && Theme.isLight)
    readonly property color panelColor: {
        if (launcherTheme === "contrast") return Theme.bg
        if (launcherTheme === "light") return Theme.text
        if (launcherTheme === "glass") return Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.82)
        if (launcherTheme === "monochrome") return Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.98)
        var alpha = Math.max(0.70, Math.min(1, Number(look.launcher_opacity || 0.97)))
        return Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, alpha)
    }
    readonly property color foreground: launcherTheme === "light" ? Theme.bg : Theme.text
    readonly property color subtle: launcherTheme === "light" ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.78) : Theme.subtext
    readonly property color faint: launcherTheme === "light" ? Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.55) : Theme.faint
    readonly property color accent: launcherTheme === "monochrome" ? foreground : Theme.ensureContrast(Theme.accent, panelColor, 2.2)
    readonly property color borderColor: launcherTheme === "contrast"
        ? Theme.ensureContrast(Theme.accent, panelColor, 2.0)
        : Theme.ensureContrast(Theme.border, panelColor, 1.20)
    readonly property color selectedColor: launcherTheme === "contrast"
        ? Theme.accent
        : Qt.rgba(accent.r, accent.g, accent.b, lightMode ? 0.16 : 0.20)
    readonly property color selectedForeground: launcherTheme === "contrast"
        ? Theme.ensureContrast(Theme.bg, selectedColor, 4.5)
        : Theme.ensureContrast(foreground, panelColor, 4.5)
    readonly property color hoverColor: Qt.rgba(accent.r, accent.g, accent.b, lightMode ? 0.08 : 0.10)
    readonly property color scrim: Qt.rgba(0, 0, 0, lightMode ? 0.18 : 0.30)

    readonly property int topInset: look.bar_visible && look.bar_position !== "bottom"
        ? Number(look.bar_height || 0) + Number(look.bar_margin_y || 0) + 8 : 8
    readonly property int bottomInset: look.bar_visible && look.bar_position === "bottom"
        ? Number(look.bar_height || 0) + Number(look.bar_margin_y || 0) + 8 : 8
    readonly property bool compactDesktop: style === "desktop" && Number(look.bar_height || 38) <= 32
    readonly property int styleWidth: style === "compact" ? 560 : style === "minimal" ? 520 : style === "wide" ? 860 : style === "spotlight" ? 760 : compactDesktop ? 600 : 680
    readonly property int cardWidth: {
        var custom = look.launcher_custom_size === true
        var width = custom ? Math.max(420, Number(look.launcher_width || 48) * 14) : styleWidth
        return Math.min(Math.max(320, root.width - 24), width)
    }
    readonly property int rowHeight: style === "compact" ? 38 : style === "minimal" ? 36 : style === "wide" ? 44 : compactDesktop ? 39 : 42
    readonly property int visibleRows: look.launcher_custom_size === true
        ? Math.max(4, Math.min(20, Number(look.launcher_rows || 10)))
        : style === "compact" ? 7 : style === "wide" ? 12 : compactDesktop ? 8 : 10
    readonly property int headerHeight: 50
    readonly property int inputHeight: 48
    readonly property int footerHeight: 32
    readonly property int sectionCount: {
        var rows = launcherState.results || []
        var count = rows.length > 0 ? 1 : 0
        for (var i = 1; i < rows.length; i++)
            if (String(rows[i].section) !== String(rows[i - 1].section)) count++
        return count
    }
    readonly property int listHeight: {
        var rows = launcherState.results || []
        var content = rows.length * rowHeight + sectionCount * 24 + 8
        var maximum = visibleRows * rowHeight + Math.max(1, sectionCount) * 24 + 8
        var available = root.height - topInset - bottomInset - 170
        return Math.max(72, Math.min(maximum, content, available))
    }
    readonly property int fixedCardY: {
        if (look.launcher_position === "top") return topInset + 8
        var work = Math.max(240, root.height - topInset - bottomInset)
        return Math.round(topInset + 8 + work * 0.14)
    }
    readonly property int availableCardHeight: Math.max(180, root.height - fixedCardY - bottomInset - 8)
    readonly property int cardHeight: Math.min(availableCardHeight, headerHeight + inputHeight + hintHeight + listHeight + footerHeight + 14)
    readonly property int cardX: Math.round((root.width - cardWidth) / 2)
    readonly property int cardY: fixedCardY
    readonly property int radius: look.launcher_link_geometry === true ? Number(look.rounding || 0) : (style === "spotlight" ? 18 : 12)
    readonly property int borderWidth: look.launcher_link_geometry === true ? Math.max(1, Number(look.border_size || 1)) : 1
    readonly property string interfaceFont: look.launcher_font === "mono" ? Theme.mono : Theme.font
    readonly property int interfaceSize: style === "compact" ? 12 : style === "wide" ? 14 : compactDesktop ? 12 : 13
    readonly property int hintHeight: look.launcher_show_hints !== false ? 21 : 0
    readonly property var prefixHints: [
        { prefix: "?", label: "web" },
        { prefix: "=", label: "calc" },
        { prefix: ">", label: "command" },
        { prefix: ":", label: "settings" },
        { prefix: "@", label: "files" },
        { prefix: ";", label: "clipboard" },
        { prefix: "/", label: "actions" },
        { prefix: "#", label: "windows" }
    ]

    function clearHistory() {
        launcherState.clearUsage()
    }

    function launcherStateModeHelp(id) {
        if (id === "all") return "apps first, then windows, recent files, settings, actions, calculator and web"
        if (id === "apps") return "installed applications ranked by fuzzy match and launch frequency"
        if (id === "files") return "recent files by default; type to search the home folder with fd"
        if (id === "settings") return "rice settings pages and system tools"
        if (id === "actions") return "lock, sleep, power, screenshot, wallpaper, settings and more"
        if (id === "windows") return "open Hyprland windows by title or class"
        if (id === "web") return "web search; supports !g, !gh, !yt, !w, !npm and other bangs"
        if (id === "calc") return "arithmetic, powers and parentheses; qalc handles units and advanced expressions"
        if (id === "clipboard") return "cliphist history; Enter copies and Delete removes"
        if (id === "commands") return "run an explicit shell command; Ctrl+Enter opens a terminal"
        return ""
    }

    property Region emptyRegion: Region {}

    screen: {
        var screens = Quickshell.screens
        if (!screens || screens.length === 0) return null
        var name = ui ? String(ui.launcherScreen || "") : ""
        return screens.find(function (item) { return item.name === name }) || screens[0]
    }
    visible: root.surfaceShown
    color: "transparent"
    surfaceFormat.opaque: false
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "rice-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: root.open ? null : emptyRegion

    SystemClock { id: clock; precision: SystemClock.Minutes }

    LauncherState {
        id: launcherState
        ui: root.ui
        settings: root.settings
    }

    function showNow() {
        exitAnimation.stop()
        root.closing = false
        root.surfaceShown = true
        launcherState.open(root.ui ? root.ui.launcherMode : "")
        card.scale = 0.965
        card.opacity = 0
        cardMotion.y = -6
        entrance.restart()
        Qt.callLater(function () { input.forceActiveFocus() })
    }

    function hideNow() {
        if (!root.surfaceShown) return
        launcherState.close()
        root.closing = true
        exitAnimation.restart()
    }

    onOpenChanged: {
        if (root.open) root.showNow()
        else if (launcherState.opened) root.hideNow()
    }

    Component.onCompleted: if (root.open) root.showNow()

    Connections {
        target: root.ui
        ignoreUnknownSignals: true
        function onLauncherModeChanged() {
            if (root.open && root.ui && String(root.ui.launcherMode).length > 0)
                launcherState.setScope(String(root.ui.launcherMode))
        }
    }

    Connections {
        target: launcherState
        function onSelectedChanged() {
            if (launcherState.selected >= 0)
                list.positionViewAtIndex(launcherState.selected, ListView.Contain)
        }
        function onResultsChanged() {
            if (launcherState.selected >= 0 && launcherState.results.length > 0)
                list.positionViewAtIndex(launcherState.selected, ListView.Contain)
        }
    }

    ParallelAnimation {
        id: entrance
        NumberAnimation {
            target: card
            property: "opacity"
            from: 0
            to: 1
            duration: Motion.duration(120)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: card
            property: "scale"
            from: 0.965
            to: 1
            duration: Motion.duration(140)
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: cardMotion
            property: "y"
            from: -6
            to: 0
            duration: Motion.duration(140)
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: exitAnimation
        NumberAnimation {
            target: card
            property: "opacity"
            from: 1
            to: 0
            duration: Motion.duration(90)
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: card
            property: "scale"
            from: 1
            to: 0.975
            duration: Motion.duration(100)
            easing.type: Easing.InCubic
        }
        NumberAnimation {
            target: cardMotion
            property: "y"
            from: 0
            to: -5
            duration: Motion.duration(100)
            easing.type: Easing.InCubic
        }
        onFinished: {
            if (!root.open) {
                root.closing = false
                root.surfaceShown = false
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: if (root.ui) root.ui.closeLauncher()
    }

    Rectangle {
        id: card
        x: root.cardX
        y: root.cardY
        width: root.cardWidth
        height: root.cardHeight
        radius: root.radius
        color: root.panelColor
        border.width: root.borderWidth
        border.color: root.borderColor
        clip: true
        opacity: 1
        transformOrigin: Item.Top
        transform: Translate { id: cardMotion; y: 0 }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: {}
        }

        Rectangle {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: root.headerHeight
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.025)
            border.width: 0

            Row {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 10

                Rectangle {
                    width: 104
                    height: 22
                    radius: 6
                    color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.12)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: launcherState.modeMeta.label.toUpperCase()
                        color: root.accent
                        font.family: Theme.mono
                        font.pixelSize: 9
                        font.letterSpacing: 1.1
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "RICE RUNNER"
                    color: root.faint
                    font.family: Theme.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1.5
                }

                Item { width: Math.max(0, parent.width - 310); height: 1 }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    color: root.foreground
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.formatDateTime(clock.date, "ddd d MMM")
                    color: root.faint
                    font.family: Theme.mono
                    font.pixelSize: 10
                }
            }

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.08)
            }
        }

        Rectangle {
            id: inputBox
            anchors.top: header.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 8
            height: root.inputHeight
            radius: Math.max(6, Math.min(12, root.radius))
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.055)
            border.width: input.activeFocus ? 1 : 0
            border.color: root.accent

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 15
                anchors.verticalCenter: parent.verticalCenter
                text: launcherState.modeMeta.glyph
                color: root.accent
                font.family: Theme.mono
                font.pixelSize: 15
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 46
                anchors.right: parent.right
                anchors.rightMargin: 48
                anchors.verticalCenter: parent.verticalCenter
                text: launcherState.mode === "all"
                    ? "Search apps, files, settings, actions…"
                    : launcherState.modeMeta.hint
                color: root.faint
                font.family: root.interfaceFont
                font.pixelSize: root.interfaceSize
                elide: Text.ElideRight
                visible: input.text.length === 0
            }

            TextInput {
                id: input
                anchors.left: parent.left
                anchors.leftMargin: 46
                anchors.right: parent.right
                anchors.rightMargin: 48
                anchors.verticalCenter: parent.verticalCenter
                text: launcherState.query
                color: root.foreground
                selectionColor: root.accent
                selectedTextColor: root.launcherTheme === "contrast" ? root.selectedForeground : root.panelColor
                font.family: root.interfaceFont
                font.pixelSize: root.interfaceSize + 1
                selectByMouse: true
                readOnly: launcherState.helpOpen
                onTextEdited: launcherState.setQuery(text)

                Keys.onPressed: function (event) {
                    var control = (event.modifiers & Qt.ControlModifier) !== 0
                    var shift = (event.modifiers & Qt.ShiftModifier) !== 0

                    if (event.key === Qt.Key_F1) {
                        launcherState.toggleHelp()
                        event.accepted = true
                        return
                    }

                    if (event.key === Qt.Key_Escape) {
                        if (launcherState.helpOpen) {
                            launcherState.helpOpen = false
                        } else if (launcherState.actionsOpen) {
                            launcherState.closeActions()
                        } else if (launcherState.query.length > 0) {
                            launcherState.setQuery("")
                        } else if (root.ui) {
                            root.ui.closeLauncher()
                        }
                        event.accepted = true
                        return
                    }

                    if (control && event.key === Qt.Key_K) {
                        if (launcherState.actionsOpen) launcherState.closeActions()
                        else launcherState.openActions()
                        event.accepted = true
                        return
                    }

                    if (launcherState.helpOpen) {
                        if (event.key === Qt.Key_Down || event.key === Qt.Key_Up
                                || event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
                            event.accepted = true
                        }
                        return
                    }

                    if (launcherState.actionsOpen) {
                        if (event.key === Qt.Key_Down) {
                            launcherState.move(1)
                            event.accepted = true
                            return
                        }
                        if (event.key === Qt.Key_Up) {
                            launcherState.move(-1)
                            event.accepted = true
                            return
                        }
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            launcherState.runAction(launcherState.actionIndex)
                            event.accepted = true
                            return
                        }
                    }

                    if (event.key === Qt.Key_Down) {
                        launcherState.move(1)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Up) {
                        launcherState.move(-1)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_PageDown) {
                        launcherState.move(8)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_PageUp) {
                        launcherState.move(-8)
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Home) {
                        launcherState.first()
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_End) {
                        launcherState.last()
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Tab) {
                        launcherState.cycleScope(shift ? -1 : 1)
                        event.accepted = true
                        return
                    }
                    if (control && event.key === Qt.Key_P) {
                        if (launcherState.currentRow && launcherState.currentRow.kind === "app")
                            launcherState.togglePin(launcherState.currentRow.entry)
                        event.accepted = true
                        return
                    }
                    if (control && event.key === Qt.Key_H) {
                        if (launcherState.currentRow && launcherState.currentRow.kind === "app")
                            launcherState.hideApp(launcherState.currentRow.entry)
                        event.accepted = true
                        return
                    }
                    if (control && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                        var ids = Prefix.ids()
                        var index = event.key - Qt.Key_1
                        if (index >= 0 && index < ids.length) launcherState.setScope(ids[index])
                        event.accepted = true
                        return
                    }
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        launcherState.launch(launcherState.selected, control)
                        event.accepted = true
                        return
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: input.text.length > 0 ? "ESC" : "F1"
                color: root.faint
                font.family: Theme.mono
                font.pixelSize: 8
                font.letterSpacing: 1
            }
        }

        Item {
            id: prefixHints
            anchors.top: inputBox.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 3
            height: root.hintHeight
            visible: height > 0
            clip: true

            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 0

                Repeater {
                    model: root.prefixHints
                    delegate: Item {
                        required property var modelData
                        width: parent.width / Math.max(1, root.prefixHints.length)
                        height: parent.height
                        clip: true

                        Row {
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                text: modelData.prefix
                                color: root.accent
                                opacity: 0.9
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.4
                            }
                            Text {
                                text: modelData.label
                                color: root.faint
                                opacity: 0.72
                                font.family: Theme.mono
                                font.pixelSize: 9
                                font.letterSpacing: 0.2
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: listArea
            anchors.top: prefixHints.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: actionArea.top
            anchors.topMargin: 4

            ListView {
                id: list
                anchors.fill: parent
                clip: true
                model: launcherState.results
                currentIndex: launcherState.selected
                boundsBehavior: Flickable.StopAtBounds
                spacing: 2
                section.property: "section"
                section.criteria: ViewSection.FullString
                section.delegate: Item {
                    width: list.width
                    height: 24
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        text: section.toUpperCase()
                        color: root.faint
                        font.family: Theme.mono
                        font.pixelSize: 8
                        font.letterSpacing: 1.4
                    }
                }

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index

                    width: list.width
                    height: root.rowHeight
                    radius: Math.max(4, Math.min(10, root.radius - 1))
                    color: index === launcherState.selected
                        ? root.selectedColor
                        : rowMouse.containsMouse ? root.hoverColor : "transparent"

                    Rectangle {
                        width: 2
                        height: Math.max(12, parent.height - 12)
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 1
                        color: root.accent
                        visible: index === launcherState.selected
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 10
                        spacing: 10

                        Item {
                            width: 26
                            height: 26
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: appIcon
                                anchors.fill: parent
                                asynchronous: true
                                cache: true
                                smooth: true
                                sourceSize: Qt.size(24, 24)
                                source: modelData.iconName ? Quickshell.iconPath(modelData.iconName, true) : ""
                                visible: source !== "" && status !== Image.Error
                                layer.enabled: visible
                                layer.effect: MultiEffect {
                                    colorizationColor: index === launcherState.selected ? root.selectedForeground : root.accent
                                    colorization: 0.95
                                    saturation: 0.05
                                    brightness: 0.03
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: appIcon.status === Image.Error || !modelData.iconName || modelData.iconName.length === 0
                                text: modelData.glyph || "\uf0c9"
                                color: index === launcherState.selected ? root.selectedForeground : root.accent
                                opacity: index === launcherState.selected ? 1 : 0.85
                                font.family: Theme.mono
                                font.pixelSize: 13
                            }
                        }

                        Column {
                            width: Math.max(0, parent.width - 54)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                width: parent.width
                                text: modelData.title || ""
                                color: index === launcherState.selected ? root.selectedForeground : root.foreground
                                font.family: root.interfaceFont
                                font.pixelSize: root.interfaceSize
                                font.weight: index === launcherState.selected ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: modelData.subtitle || ""
                                color: index === launcherState.selected ? root.selectedForeground : root.faint
                                opacity: index === launcherState.selected ? 0.8 : 1
                                font.family: root.interfaceFont
                                font.pixelSize: Math.max(9, root.interfaceSize - 2)
                                elide: Text.ElideRight
                                visible: text.length > 0
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: index === launcherState.selected ? "↵" : ""
                            color: root.selectedForeground
                            font.family: Theme.mono
                            font.pixelSize: 13
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: launcherState.selected = index
                        onClicked: launcherState.launch(index, false)
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                visible: launcherState.results.length === 0
                spacing: 8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: launcherState.modeMeta.glyph
                    color: root.accent
                    font.family: Theme.mono
                    font.pixelSize: 26
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: launcherState.mode === "all" ? "Start typing to search" : launcherState.modeMeta.label + " mode"
                    color: root.foreground
                    font.family: root.interfaceFont
                    font.pixelSize: 14
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: launcherState.modeMeta.hint + "  ·  F1 for help"
                    color: root.faint
                    font.family: Theme.mono
                    font.pixelSize: 10
                }
            }
        }

        Rectangle {
            id: actionArea
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: footer.top
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: launcherState.actionsOpen && launcherState.currentActions.length > 0 ? 40 : 0
            visible: height > 0
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.035)
            radius: 7

            ListView {
                anchors.fill: parent
                anchors.margins: 3
                orientation: ListView.Horizontal
                model: launcherState.currentActions
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: Math.max(92, actionText.implicitWidth + 26)
                    height: 34
                    radius: 5
                    color: index === launcherState.actionIndex ? root.selectedColor : root.hoverColor

                    Row {
                        anchors.centerIn: parent
                        spacing: 7
                        Text {
                            text: modelData.glyph || "\uf0ad"
                            color: index === launcherState.actionIndex ? root.selectedForeground : root.accent
                            opacity: index === launcherState.actionIndex ? 1 : 0.85
                            font.family: Theme.mono
                            font.pixelSize: 11
                        }
                        Text {
                            id: actionText
                            text: modelData.name || ""
                            color: index === launcherState.actionIndex ? root.selectedForeground : root.foreground
                            font.family: root.interfaceFont
                            font.pixelSize: 10
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            launcherState.actionIndex = index
                            launcherState.runAction(index)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.footerHeight
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.02)
            border.width: 0

            Row {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 12

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: launcherState.modeMeta.label.toUpperCase()
                    color: root.accent
                    font.family: Theme.mono
                    font.pixelSize: 8
                    font.letterSpacing: 1.2
                }

                Text {
                    width: Math.max(0, parent.width - 220)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.look.launcher_show_hints !== false
                    text: launcherState.filesLoading || launcherState.clipboardLoading || launcherState.calcLoading
                        ? "Loading…"
                        : (launcherState.commandConfirm && launcherState.pendingCommand.length > 0
                            ? "ENTER AGAIN TO RUN"
                            : "ENTER OPEN · CTRL+K ACTIONS · TAB SCOPE · F1 HELP")
                    color: root.faint
                    font.family: Theme.mono
                    font.pixelSize: 8
                    font.letterSpacing: 0.8
                    elide: Text.ElideRight
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.look.launcher_counter !== false
                    text: launcherState.results.length + " RESULTS"
                    color: root.faint
                    font.family: Theme.mono
                    font.pixelSize: 8
                    font.letterSpacing: 1
                }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.bottomMargin: 8
            radius: Math.max(0, root.radius - 1)
            color: Qt.rgba(root.panelColor.r, root.panelColor.g, root.panelColor.b, 1)
            opacity: launcherState.helpOpen ? 1 : 0
            visible: opacity > 0
            z: 20

            MouseArea {
                anchors.fill: parent
                onClicked: launcherState.helpOpen = false
            }

            Flickable {
                anchors.fill: parent
                anchors.margins: 18
                clip: true
                contentHeight: helpColumn.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: helpColumn
                    width: parent.width
                    spacing: 10

                    Row {
                        width: parent.width
                        Text {
                            text: "RUNNER MODES + KEYS"
                            color: root.accent
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.letterSpacing: 1.4
                        }
                        Item { width: Math.max(0, parent.width - 320); height: 1 }
                        Text {
                            text: "F1 / ESC CLOSE"
                            color: root.faint
                            font.family: Theme.mono
                            font.pixelSize: 9
                        }
                    }

                    Repeater {
                        model: Prefix.modes
                        delegate: Row {
                            required property var modelData
                            width: helpColumn.width
                            spacing: 12
                            Text {
                                width: 145
                                text: modelData.hint
                                color: root.accent
                                font.family: Theme.mono
                                font.pixelSize: 10
                                elide: Text.ElideRight
                            }
                            Text {
                                width: Math.max(0, helpColumn.width - 157)
                                text: modelData.label + "  ·  " + root.launcherStateModeHelp(modelData.id)
                                color: root.subtle
                                font.family: root.interfaceFont
                                font.pixelSize: 10
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.10)
                    }

                    Text {
                        width: parent.width
                        text: "Enter open · Ctrl+Enter alternate · Ctrl+K actions · Tab / Shift+Tab scope · Ctrl+1…9 direct scope · Ctrl+P pin · Ctrl+H hide · Esc clear then close"
                        color: root.faint
                        font.family: Theme.mono
                        font.pixelSize: 9
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

    }
}
