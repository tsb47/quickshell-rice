import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "."
import "WallpaperModel.js" as WallpaperModel

Item {
    id: root
    property var editor
    property string selectedPath: editor.draft.wallpaper
    property bool userSelected: false
    property bool optionsOpen: false
    property bool restored: false
    property string message: ""
    property string pendingSelection: ""
    property string applyTo: "*"
    readonly property string currentPath: editor.draft.wallpaper
    readonly property var selected: editor.walls.find(w => w.path === selectedPath) || null
    readonly property int thumbnailItems: grid.contentItem.children.length
    readonly property real scrollPosition: grid.contentY
    readonly property var filteredWalls: WallpaperModel.filter(editor.walls, editor.query, editor.collection, editor.draft, currentPath)
    function url(path) {
        return WallpaperModel.url(path);
    }
    function favourite(path) {
        return WallpaperModel.favourite(editor.draft, path);
    }
    function toggleFavourite(path) {
        editor.setValue("wallpaper_favourites", WallpaperModel.toggled(editor.draft, path));
    }
    function choose(path, apply) {
        userSelected = true;
        selectedPath = path;
        if (apply)
            applySelection();
    }
    function applySelection() {
        if (!selectedPath)
            return;
        if (root.applyTo && root.applyTo !== "*")
            root.editor.setWallpaperFor(root.applyTo, root.selectedPath);
        else
            root.editor.setWallpaperGlobal(root.selectedPath);
    }
    function step(delta, apply) {
        if (!filteredWalls.length)
            return;
        let i = filteredWalls.findIndex(w => w.path === selectedPath);
        i = (i + delta + filteredWalls.length) % filteredWalls.length;
        grid.currentIndex = i;
        grid.positionViewAtIndex(i, GridView.Contain);
        choose(filteredWalls[i].path, apply);
    }
    function shuffle() {
        const pool = filteredWalls.filter(w => w.path !== currentPath);
        const pick = (pool.length ? pool : filteredWalls)[Math.floor(Math.random() * (pool.length || filteredWalls.length))];
        if (pick)
            choose(pick.path, true);
    }
    function focusSearch() {
        search.forceActiveFocus();
        search.selectAll();
    }
    function restoreScroll() {
        if (!restored) {
            restored = true;
            Qt.callLater(() => {
                const i = filteredWalls.findIndex(w => w.path === selectedPath);
                if (i >= 0)
                    grid.currentIndex = i;
                if (!editor.ui.wallpaperVisited && i >= 0)
                    grid.positionViewAtIndex(i, GridView.Center);
                else
                    grid.contentY = Math.max(0, Math.min(editor.ui.wallpaperScroll, grid.contentHeight - grid.height));
                editor.ui.wallpaperVisited = true;
            });
        }
    }
    function findCurrent() {
        editor.collection = "all";
        editor.query = "";
        selectedPath = currentPath;
        userSelected = false;
        Qt.callLater(() => {
            const i = filteredWalls.findIndex(w => w.path === currentPath);
            if (i >= 0) {
                grid.currentIndex = i;
                grid.positionViewAtIndex(i, GridView.Center);
            } else
                message = "The current image is outside this library. Use Add images to include it.";
        });
    }
    function importFiles(paths) {
        WallpaperLibrary.importFiles(paths);
    }
    Connections {
        target: root.editor
        function onWallsChanged() {
            if (root.pendingSelection) {
                root.selectedPath = root.pendingSelection;
                root.userSelected = true;
                root.pendingSelection = "";
                Qt.callLater(() => {
                    const i = root.filteredWalls.findIndex(w => w.path === root.selectedPath);
                    if (i >= 0) {
                        grid.currentIndex = i;
                        grid.positionViewAtIndex(i, GridView.Center);
                    }
                });
            }
        }
    }
    Connections {
        target: WallpaperLibrary
        function onLastImportChanged() {
            const result = WallpaperLibrary.lastImport || ({});
            root.message = result.message || "";
            if (result.ok && !result.cancelled) {
                root.pendingSelection = result.paths && result.paths.length ? result.paths[0] : "";
                root.editor.query = "";
                root.editor.collection = "all";
                root.editor.refreshWallpapers(true);
            }
        }
    }
    ColumnLayout {
        anchors.fill: parent
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Field {
                id: search
                Layout.fillWidth: true
                text: root.editor.query
                placeholderText: "Search wallpaper names or folders…"
                Accessible.name: "Search wallpapers"
                onTextEdited: root.editor.query = text
            }
            ActionButton {
                symbol: "close"
                tooltip: "Clear search"
                visible: search.text.length > 0
                onClicked: root.editor.query = ""
            }
            ActionButton {
                text: WallpaperLibrary.importing ? "Adding…" : "Add images…"
                enabled: !WallpaperLibrary.importing
                onClicked: root.importFiles(null)
            }
            ActionButton {
                text: "Find current"
                onClicked: root.findCurrent()
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Choice {
                value: root.editor.collection
                choices: [
                    {
                        label: "All folders",
                        value: "all"
                    },
                    {
                        label: "Favourites",
                        value: "favourites"
                    },
                    {
                        label: "Recently used",
                        value: "recent"
                    }
                ].concat(Array.from(new Set(root.editor.walls.map(w => w.folder))).sort().map(f => ({
                            label: f === "." ? "Main folder" : f,
                            value: "folder:" + f
                        })))
                onChosen: value => root.editor.collection = value
            }
            Choice {
                value: root.editor.draft.wallpaper_sort
                choices: [
                    {
                        label: "Sort: name",
                        value: "name"
                    },
                    {
                        label: "Sort: recently modified",
                        value: "newest"
                    },
                    {
                        label: "Sort: recently used",
                        value: "recent"
                    }
                ]
                onChosen: value => root.editor.setValue("wallpaper_sort", value)
            }
            ActionButton {
                text: root.optionsOpen ? "Hide options" : "Picker options"
                onClicked: root.optionsOpen = !root.optionsOpen
            }
            ActionButton {
                text: "Refresh"
                onClicked: root.editor.refreshWallpapers(true)
            }
            ActionButton {
                text: "Shuffle"
                enabled: root.filteredWalls.length > 0
                onClicked: root.shuffle()
            }
            SectionLabel {
                text: root.filteredWalls.length + " images"
                height: 36
                verticalAlignment: Text.AlignVCenter
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.optionsOpen
            spacing: 8
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Choice {
                    width: 220
                    value: root.applyTo
                    choices: [
                        {
                            label: "All screens",
                            value: "*"
                        }
                    ].concat(Quickshell.screens.map(screen => ({
                                label: screen.name,
                                value: screen.name
                            })))
                    onChosen: value => root.applyTo = value
                }
                Choice {
                    width: 240
                    value: root.editor.draft.wallpaper_apply_mode
                    choices: [
                        {
                            label: "Click applies immediately",
                            value: "instant"
                        },
                        {
                            label: "Browse first, then Apply",
                            value: "browse"
                        }
                    ]
                    onChosen: value => root.editor.setValue("wallpaper_apply_mode", value)
                }
                Choice {
                    value: root.editor.draft.wallpaper_fit
                    choices: [
                        {
                            label: "Fill screen · crop",
                            value: "crop"
                        },
                        {
                            label: "Fit whole image",
                            value: "fit"
                        }
                    ]
                    onChosen: value => root.editor.setValue("wallpaper_fit", value)
                }
                SectionLabel {
                    text: "Fade transition · fixed"
                    height: 36
                    verticalAlignment: Text.AlignVCenter
                }
                Choice {
                    value: root.editor.draft.theme_mode || "auto"
                    choices: [
                        {
                            label: "Theme: auto light/dark",
                            value: "auto"
                        },
                        {
                            label: "Theme: dark",
                            value: "dark"
                        },
                        {
                            label: "Theme: light",
                            value: "light"
                        }
                    ]
                    onChosen: value => root.editor.setValue("theme_mode", value)
                }
            }
            SettingSlider {
                Layout.fillWidth: true
                label: "Thumbnail size"
                from: 140
                to: 280
                step: 20
                unit: "px"
                value: root.editor.draft.wallpaper_thumbnail_size
                onChanged: value => root.editor.setValue("wallpaper_thumbnail_size", value)
            }
            SettingSlider {
                Layout.fillWidth: true
                label: "Fade duration"
                from: 450
                to: 1000
                step: 25
                unit: "ms"
                value: root.editor.draft.wallpaper_duration
                onChanged: value => root.editor.setValue("wallpaper_duration", value)
            }
        }
        SectionLabel {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: root.editor.draft.wallpaper_apply_mode === "instant" ? "Click to apply · Arrow keys browse · Enter applies · Space opens preview · Star any image to favourite it" : "Browse without replacing your wallpaper · Apply selected when ready · Space opens preview"
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            spacing: 16
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 160
                Layout.minimumHeight: 0
                clip: true
                cellWidth: width / Math.max(1, Math.floor(width / root.editor.draft.wallpaper_thumbnail_size))
                cellHeight: cellWidth * .58 + 44
                cacheBuffer: cellHeight * 2
                reuseItems: true
                model: root.visible ? root.filteredWalls : []
                keyNavigationEnabled: true
                focus: true
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    active: true
                }
                Keys.onPressed: event => {
                    if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down, Qt.Key_Home, Qt.Key_End, Qt.Key_PageUp, Qt.Key_PageDown].indexOf(event.key) >= 0)
                        Qt.callLater(() => {
                            if (grid.currentIndex >= 0 && grid.currentIndex < root.filteredWalls.length)
                                root.choose(root.filteredWalls[grid.currentIndex].path, false);
                        });
                }
                Keys.onReturnPressed: root.applySelection()
                Keys.onEnterPressed: root.applySelection()
                Keys.onSpacePressed: root.editor.wallpaperPreview = true
                delegate: Controls.AbstractButton {
                    id: tile
                    required property var modelData
                    required property int index
                    width: grid.cellWidth - 10
                    height: grid.cellHeight - 10
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    Accessible.name: modelData.name + (root.currentPath === modelData.path ? ", current wallpaper" : "")
                    onClicked: {
                        grid.currentIndex = index;
                        root.choose(modelData.path, root.editor.draft.wallpaper_apply_mode === "instant");
                        grid.forceActiveFocus();
                    }
                    onDoubleClicked: root.editor.wallpaperPreview = true
                    Hint {
                        visible: tile.hovered && !favouriteButton.hovered
                        text: tile.modelData.filename + "\n" + tile.modelData.width + " × " + tile.modelData.height + " · " + tile.modelData.folder
                    }
                    background: ClippingRectangle {
                        radius: 9
                        color: Theme.surface
                        Image {
                            id: thumb
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: parent.height - 40
                            source: tile.modelData.url
                            sourceSize.width: 400
                            sourceSize.height: 260
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            cache: true
                        }
                        Text {
                            anchors.centerIn: thumb
                            visible: thumb.status !== Image.Ready
                            text: thumb.status === Image.Error ? "Image unavailable" : "Loading…"
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCompact
                            color: Theme.faint
                        }
                        Text {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 7
                            height: 28
                            text: tile.modelData.name
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.family: Theme.font
                            font.pixelSize: Theme.typeCompact
                            color: Theme.text
                        }
                        Rectangle {
                            visible: root.currentPath === tile.modelData.path
                            x: 7
                            y: 7
                            width: 58
                            height: 22
                            radius: 5
                            color: Theme.bg
                            Text {
                                anchors.centerIn: parent
                                text: "Current"
                                font.family: Theme.font
                                font.pixelSize: Theme.typeCaption
                                color: Theme.text
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            radius: 9
                            border.width: root.selectedPath === tile.modelData.path || tile.activeFocus ? 2 : 1
                            border.color: root.selectedPath === tile.modelData.path || tile.activeFocus ? Theme.accent : Theme.border
                        }
                    }
                    ActionButton {
                        id: favouriteButton
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 5
                        width: 30
                        height: 28
                        text: root.favourite(tile.modelData.path) ? "★" : "☆"
                        tooltip: root.favourite(tile.modelData.path) ? "Remove favourite" : "Add favourite"
                        onClicked: root.toggleFavourite(tile.modelData.path)
                    }
                }
                Text {
                    anchors.centerIn: parent
                    width: Math.max(100, parent.width - 24)
                    visible: root.filteredWalls.length === 0
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: !root.editor.catalogueLoaded ? "Loading wallpaper library…" : root.editor.libraryError || root.editor.query ? root.editor.libraryError || "No matches. Clear the search or choose another folder." : root.editor.collection === "favourites" ? "Star images to build your favourites." : "No images here. Add images or drop them into this window."
                    font.family: Theme.font
                    font.pixelSize: Theme.typeLabel
                    color: Theme.subtext
                }
            }
            Flickable {
                visible: root.width >= 780
                Layout.preferredWidth: 230
                Layout.minimumWidth: 230
                Layout.maximumWidth: 230
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                clip: true
                contentHeight: details.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: Controls.ScrollBar {}
                ColumnLayout {
                    id: details
                    width: parent.width
                    spacing: 10
                    SectionLabel {
                        text: "Selected preview"
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 230 * (root.editor.screen ? root.editor.screen.height / root.editor.screen.width : .5625)
                        color: "black"
                        radius: 6
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: root.visible && root.selectedPath ? root.url(root.selectedPath) : ""
                            asynchronous: true
                            sourceSize.width: 460
                            fillMode: root.editor.draft.wallpaper_fit === "fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.selected ? root.selected.name : "Select an image"
                        wrapMode: Text.WordWrap
                        font.family: Theme.font
                        font.pixelSize: Theme.typeLarge
                        color: Theme.text
                    }
                    SectionLabel {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: root.selected ? root.selected.width + " × " + root.selected.height + " · " + (root.selected.bytes < 1048576 ? Math.max(1, Math.round(root.selected.bytes / 1024)) + " KB" : (root.selected.bytes / 1048576).toFixed(1) + " MB") + "\n" + (root.selected.folder === "." ? "Main folder" : root.selected.folder) : ""
                    }
                    ActionButton {
                        text: "Open image folder"
                        enabled: !!root.selected
                        onClicked: Quickshell.execDetached(["xdg-open", root.selectedPath.slice(0, root.selectedPath.lastIndexOf('/'))])
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            ActionButton {
                text: "Previous image"
                enabled: root.filteredWalls.length > 0
                onClicked: root.step(-1, root.editor.draft.wallpaper_apply_mode === "instant")
            }
            ActionButton {
                text: "Next image"
                enabled: root.filteredWalls.length > 0
                onClicked: root.step(1, root.editor.draft.wallpaper_apply_mode === "instant")
            }
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                text: "Large preview"
                enabled: !!root.selected
                onClicked: root.editor.wallpaperPreview = true
            }
            ActionButton {
                text: root.currentPath === root.selectedPath ? "Current wallpaper" : "Apply selected"
                primary: root.currentPath !== root.selectedPath
                enabled: !!root.selected && root.currentPath !== root.selectedPath && !root.editor.settings.busy
                onClicked: root.applySelection()
            }
        }
        SectionLabel {
            visible: root.message.length > 0
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: root.message
        }
    }
    DropArea {
        id: drop
        anchors.fill: parent
        enabled: root.visible && !WallpaperLibrary.importing
        onDropped: event => {
            if (event.hasUrls) {
                const paths = event.urls.filter(u => u.toString().startsWith("file://")).map(u => decodeURIComponent(u.toString().slice(7)));
                if (paths.length)
                    root.importFiles(paths);
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: drop.containsDrag
        radius: 10
        color: Theme.surfaceFill(.9)
        border.width: 2
        border.color: Theme.accent
        Text {
            anchors.centerIn: parent
            text: "Drop images to add them to the library"
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Theme.typeTitle
        }
    }
}
