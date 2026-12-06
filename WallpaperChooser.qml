import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "."
import "WallpaperModel.js" as WallpaperModel

PanelWindow {
    id: root
    property var ui
    property var settings
    property var walls: []
    property string query: ""
    property string collection: "all"
    property bool initialCollectionSet: false
    property string selectedPath: ""
    property string originalWallpaper: settings.data.wallpaper || ""
    property bool catalogueLoaded: false
    property string libraryError: ""
    property bool picked: false
    property string pickedPath: ""
    property bool committed: false
    property real introFade: 1
    property var originalRoles: ({})
    property bool originalIsLight: false
    property bool ready: false
    property int currentIndex: -1
    property int visualIndex: 0
    property real carouselPhase: 0
    property int stepDirection: 0
    property int stepCount: 0
    property int preparedIndex: 0
    property real lastPreparedPhase: 0
    property var paletteCache: ({})
    property string palettePath: ""
    property bool palettePending: false

    readonly property string helper: Quickshell.env("RICE_STAGE_HELPER") || Paths.helper("rice-stage")
    readonly property string themeHelper: Quickshell.env("RICE_THEME_HELPER") || Paths.helper("rice-theme")
    readonly property string currentPath: settings.data.wallpaper || ""
    readonly property string cacheRoot: Paths.cache + "/rice"
    readonly property string catalogueCachePath: cacheRoot + "/wallpapers.json"
    readonly property var folders: WallpaperModel.folders(walls)
    readonly property real cardWidth: Math.min(560, width * 0.35)
    readonly property real cardHeight: cardWidth * 9 / 16
    readonly property real stepAngle: 18
    readonly property int ringCount: 20
    readonly property int ringHalf: 10
    readonly property real carouselRadius: Math.max(780, width * 0.56)
    readonly property real backdropScale: 0.45
    readonly property var filteredWalls: WallpaperModel.filter(walls, query, collection, settings.data, currentPath)
    function isFavourite(path) {
        return WallpaperModel.favourite(settings.data, path);
    }
    function url(path) {
        return WallpaperModel.url(path);
    }
    property double lastCue: 0
    function cue() {
        const now = Date.now();
        if (now - lastCue < 120)
            return;
        lastCue = now;
        Quickshell.execDetached(["paplay", "--volume=12000", "/usr/share/sounds/freedesktop/stereo/audio-volume-change.oga"]);
    }
    function cancelPending() {
        paletteTimer.stop();
        picked = false;
        pickedPath = "";
    }
    function restoreTheme() {
        if (root.originalRoles && Object.keys(root.originalRoles).length)
            Theme.colors = root.originalRoles;
        Theme.isLight = root.originalIsLight;
    }
    function adoptCatalogue(rows) {
        if (!Array.isArray(rows)) {
            root.libraryError = "Could not load the wallpaper library.";
            return;
        }
        root.walls = rows;
        root.libraryError = "";
        root.catalogueLoaded = true;
        if (!root.initialCollectionSet) {
            root.initialCollectionSet = true;
            const names = Array.from(new Set(rows.map(w => w.folder)));
            const preferred = names.find(f => /^favourites? wallpapers?$/i.test(f)) || names.find(f => /^favorites?$/i.test(f)) || names.find(f => /favourite|favorite/i.test(f));
            const starred = settings.data.wallpaper_favourites || [];
            if (preferred && rows.some(w => w.folder === preferred))
                root.collection = "folder:" + preferred;
            else if (starred.length > 0)
                root.collection = "favourites";
            else
                root.collection = "all";
        }
        root.selectedPath = root.currentPath;
        Qt.callLater(() => {
            root.relocate();
            root.ready = root.filteredWalls.length > 0;
        });
    }
    function startCatalogue() {
        if (root.catalogueLoaded || catalogue.running)
            return;
        catalogue.running = true;
    }
    function applyPalette(roles, mode) {
        if (!roles || settings.data.theme_auto === false)
            return;
        Theme.colors = Object.assign({}, Theme.colors, roles);
        if (mode)
            Theme.isLight = mode === "light";
    }
    function requestPalette(path) {
        if (!path || settings.data.theme_auto === false)
            return;
        if (stepAnim.running) {
            if (path === selectedPath)
                paletteTimer.restart();
            return;
        }
        const cached = paletteCache[path];
        if (cached) {
            applyPalette(cached.roles, cached.mode);
            return;
        }
        palettePath = path;
        if (paletteProc.running) {
            palettePending = true;
            return;
        }
        paletteProc.command = ["/usr/bin/python3", themeHelper, "preview", "--wallpaper", path];
        paletteProc.running = true;
    }
    function toggleFavourite(path) {
        const list = (settings.data.wallpaper_favourites || []).slice();
        const index = list.indexOf(path);
        if (index >= 0)
            list.splice(index, 1);
        else
            list.push(path);
        settings.change("wallpaper_favourites", list);
    }
    function mod(value, n) {
        return ((value % n) + n) % n;
    }
    function shortestDelta(from, to, n) {
        if (n <= 1)
            return 0;
        let delta = mod(to - from, n);
        if (delta > n / 2)
            delta -= n;
        return delta;
    }
    function signedRingOffset(index) {
        return index <= ringHalf ? index : index - ringCount;
    }
    function initializeRing(base) {
        const n = filteredWalls.length;
        stepAnim.stop();
        stepDirection = 0;
        stepCount = 0;
        carouselPhase = 0;
        if (n === 0) {
            visualIndex = 0;
            preparedIndex = 0;
            lastPreparedPhase = 0;
            return;
        }
        visualIndex = mod(base, n);
        preparedIndex = visualIndex;
        lastPreparedPhase = 0;
        for (let k = 0; k < ringCount; k++) {
            ringModel.setProperty(k, "wallIndex", mod(visualIndex + signedRingOffset(k), n));
        }
    }
    function prepareAt(phase, base, direction) {
        const n = filteredWalls.length;
        if (n === 0)
            return;
        const back = mod(Math.round((180 - phase) / stepAngle), ringCount);
        const value = mod(base + ringHalf * direction, n);
        if (ringModel.get(back).wallIndex !== value)
            ringModel.setProperty(back, "wallIndex", value);
    }
    function prepareAlongPath() {
        if (!stepAnim.running || stepDirection === 0)
            return;
        const n = filteredWalls.length;
        if (n === 0)
            return;
        const traveled = (lastPreparedPhase - carouselPhase) * stepDirection;
        if (traveled < stepAngle - 0.01)
            return;
        const crossed = Math.floor(traveled / stepAngle + 0.0001);
        let base = preparedIndex;
        let phase = lastPreparedPhase;
        for (let i = 0; i < crossed; i++) {
            phase -= stepDirection * stepAngle;
            base = mod(base + stepDirection, n);
            prepareAt(phase, base, stepDirection);
        }
        preparedIndex = base;
        lastPreparedPhase = carouselPhase;
    }
    onCarouselPhaseChanged: prepareAlongPath()
    function startStep(direction, steps) {
        const n = filteredWalls.length;
        if (n === 0 || direction === 0)
            return;
        if (stepAnim.running)
            return;
        const count = Math.max(1, Math.round(steps || 1));
        if (!Motion.enabled) {
            initializeRing(mod(visualIndex + direction * count, n));
            return;
        }
        stepDirection = direction;
        stepCount = count;
        preparedIndex = visualIndex;
        lastPreparedPhase = carouselPhase;
        prepareAt(carouselPhase, visualIndex, direction);
        const extra = Math.min(8, count) - 1;
        stepAnim.duration = Motion.duration(180 + extra * 30);
        stepAnim.from = carouselPhase;
        stepAnim.to = carouselPhase - direction * stepAngle * count;
        stepAnim.start();
    }
    function finishStep() {
        const n = filteredWalls.length;
        if (n === 0)
            return;
        carouselPhase = mod(carouselPhase, 360);
        visualIndex = mod(visualIndex + stepDirection * stepCount, n);
        preparedIndex = visualIndex;
        lastPreparedPhase = carouselPhase;
        stepDirection = 0;
        stepCount = 0;
        driveCarousel();
    }
    function driveCarousel() {
        const n = filteredWalls.length;
        if (n === 0 || currentIndex < 0 || stepAnim.running)
            return;
        const delta = shortestDelta(visualIndex, currentIndex, n);
        if (delta === 0)
            return;
        startStep(delta > 0 ? 1 : -1, Math.abs(delta));
    }
    function choose(path, apply) {
        if (!path)
            return;
        selectedPath = path;
        if (apply) {
            picked = true;
            pickedPath = path;
            cue();
            paletteTimer.restart();
        }
        const index = filteredWalls.findIndex(w => w.path === path);
        if (index >= 0) {
            currentIndex = index;
            driveCarousel();
        }
    }
    function move(delta) {
        if (stepAnim.running)
            return;
        const list = filteredWalls;
        if (!list.length)
            return;
        let index = currentIndex;
        if (index < 0)
            index = 0;
        else
            index = mod(index + delta, list.length);
        choose(list[index].path, true);
        keys.forceActiveFocus();
    }
    function shuffle() {
        if (stepAnim.running)
            return;
        const list = filteredWalls.filter(w => w.path !== selectedPath);
        const pool = list.length ? list : filteredWalls;
        if (!pool.length)
            return;
        choose(pool[Math.floor(Math.random() * pool.length)].path, true);
    }
    function revert() {
        if (!originalWallpaper)
            return;
        if (filteredWalls.some(w => w.path === originalWallpaper)) {
            choose(originalWallpaper, true);
        } else {
            query = "";
            collection = "all";
            search.text = "";
            Qt.callLater(() => {
                root.relocate();
                root.choose(root.originalWallpaper, true);
            });
        }
    }
    function relocate() {
        const index = filteredWalls.findIndex(w => w.path === selectedPath);
        if (index >= 0) {
            currentIndex = index;
            initializeRing(index);
        } else if (filteredWalls.length > 0 && collection !== "all") {
            // When filtering into a folder, make the first result the live
            // selection so the first arrow press moves the carousel instead of
            // silently selecting the already-fronted card. It is a preview,
            // not a committed choice.
            cancelPending();
            selectedPath = filteredWalls[0].path;
            currentIndex = 0;
            initializeRing(0);
        } else {
            cancelPending();
            currentIndex = -1;
            initializeRing(0);
        }
        ready = filteredWalls.length > 0;
        updatePreloads();
    }
    function updatePreloads() {
        const n = filteredWalls.length;
        if (n === 0) {
            preloadPrev1.source = "";
            preloadNext1.source = "";
            preloadPrev2.source = "";
            preloadNext2.source = "";
            return;
        }
        const i = filteredWalls.findIndex(w => w.path === selectedPath);
        if (i < 0) {
            preloadPrev1.source = "";
            preloadNext1.source = "";
            preloadPrev2.source = "";
            preloadNext2.source = "";
            return;
        }
        preloadPrev1.source = url(filteredWalls[mod(i - 1, n)].path);
        preloadNext1.source = url(filteredWalls[mod(i + 1, n)].path);
        preloadPrev2.source = url(filteredWalls[mod(i - 2, n)].path);
        preloadNext2.source = url(filteredWalls[mod(i + 2, n)].path);
    }
    function close() {
        paletteTimer.stop();
        const target = picked ? pickedPath : "";
        const commit = target && target !== currentPath;
        if (commit) {
            committed = true;
            settings.change("wallpaper", target);
        } else if (!picked && currentPath === originalWallpaper) {
            restoreTheme();
        }
        picked = false;
        pickedPath = "";
        settings.flush();
        ui.closeWallpapers();
    }

    visible: ui.wallpaperPickerOpen
    onVisibleChanged: {
        if (visible) {
            introFade = 1;
            introAnim.restart();
        } else {
            introAnim.stop();
            introFade = 1;
        }
    }
    screen: Quickshell.screens.find(s => s.name === ui.screen) || Quickshell.screens[0] || null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.bg
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "rice-wallpaper-chooser"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Process {
        id: catalogue
        command: ["/usr/bin/python3", root.helper, "wallpapers"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.adoptCatalogue(JSON.parse(text));
                } catch (error) {
                    root.libraryError = "Could not load the wallpaper library.";
                }
            }
        }
    }
    FileView {
        id: catalogueCache
        path: root.catalogueCachePath
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const value = JSON.parse(text());
                if (Array.isArray(value))
                    root.adoptCatalogue(value);
                else
                    root.startCatalogue();
            } catch (error) {
                root.startCatalogue();
            }
        }
        onLoadFailed: root.startCatalogue()
    }
    Process {
        id: thumbnailer
        command: ["/usr/bin/python3", root.helper, "thumbnails"]
    }
    Timer {
        id: searchDebounce
        interval: 120
        onTriggered: {
            root.cancelPending();
            root.query = search.text;
            root.relocate();
        }
    }
    Timer {
        id: paletteTimer
        interval: 800
        onTriggered: root.requestPalette(root.selectedPath)
    }
    Process {
        id: paletteProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (value && value.roles) {
                        root.paletteCache[root.palettePath] = {
                            roles: value.roles,
                            mode: value.mode || ""
                        };
                        if (root.visible && root.palettePath === root.selectedPath)
                            root.applyPalette(value.roles, value.mode || "");
                    }
                } catch (error) {}
            }
        }
        onExited: {
            if (root.palettePending) {
                root.palettePending = false;
                root.requestPalette(root.selectedPath);
            }
        }
    }
    ListModel {
        id: ringModel
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
        ListElement {
            wallIndex: 0
        }
    }
    NumberAnimation {
        id: introAnim
        target: root
        property: "introFade"
        from: 1
        to: 0
        duration: Motion.duration(320)
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: stepAnim
        target: root
        property: "carouselPhase"
        duration: Motion.duration(180)
        easing.type: Easing.OutQuart
        onFinished: root.finishStep()
    }
    Component.onCompleted: {
        root.originalRoles = Object.assign({}, Theme.colors);
        root.originalIsLight = Theme.isLight;
        thumbnailer.running = true;
        if (root.visible) {
            root.introFade = 1;
            introAnim.restart();
        }
    }
    Component.onDestruction: if (!root.committed && !root.picked && root.currentPath === root.originalWallpaper)
        root.restoreTheme()

    Item {
        id: backdrop
        anchors.fill: parent
        property string front: "A"
        property bool transitioning: false
        property string transitionType: "fade"
        property real transitionProgress: 0
        property string currentUrl: ""
        property string pendingUrl: ""
        property string pendingLayer: ""
        property string queuedUrl: ""
        property string lastType: ""

        readonly property var transitionTypes: ["fade"]

        function isFront(name) {
            return name === front;
        }
        function layerVisible(name, moving, frontName) {
            return name === frontName || moving;
        }
        function layerX(name, p, moving, frontName, t) {
            if (!moving)
                return 0;
            const incoming = name !== frontName;
            const w = width;
            if (!incoming) {
                if (t === "slideLeft" || t === "slideUpLeft" || t === "slideDownLeft")
                    return -p * w;
                if (t === "slideRight" || t === "slideUpRight" || t === "slideDownRight")
                    return p * w;
                return 0;
            }
            if (t === "slideLeft")
                return (1 - p) * w;
            if (t === "slideRight")
                return -(1 - p) * w;
            if (t === "slideUpLeft" || t === "slideDownLeft")
                return (1 - p) * w;
            if (t === "slideUpRight" || t === "slideDownRight")
                return -(1 - p) * w;
            if (t === "wipeRight")
                return w - p * w;
            return 0;
        }
        function layerY(name, p, moving, frontName, t) {
            if (!moving)
                return 0;
            const incoming = name !== frontName;
            const h = height;
            if (!incoming) {
                if (t === "slideUp" || t === "slideUpLeft" || t === "slideUpRight")
                    return -p * h;
                if (t === "slideDown" || t === "slideDownLeft" || t === "slideDownRight")
                    return p * h;
                return 0;
            }
            if (t === "slideUp" || t === "slideUpLeft" || t === "slideUpRight")
                return (1 - p) * h;
            if (t === "slideDown" || t === "slideDownLeft" || t === "slideDownRight")
                return -(1 - p) * h;
            if (t === "wipeBottom")
                return h - p * h;
            return 0;
        }
        function layerWidth(name, p, moving, frontName, t) {
            if (!moving)
                return width;
            if (name === frontName)
                return width;
            if (t === "wipeLeft" || t === "wipeRight")
                return Math.max(0, p * width);
            return width;
        }
        function layerHeight(name, p, moving, frontName, t) {
            if (!moving)
                return height;
            if (name === frontName)
                return height;
            if (t === "wipeTop" || t === "wipeBottom")
                return Math.max(0, p * height);
            return height;
        }
        function layerOpacity(name, p, moving, frontName, t) {
            if (!moving)
                return name === frontName ? 1 : 0;
            const incoming = name !== frontName;
            if (t === "fade" || t === "zoom" || t === "zoomIn" || t === "zoomOut" || t.startsWith("flip"))
                return incoming ? p : 1 - p;
            return 1;
        }
        function layerScale(name, p, moving, frontName, t) {
            if (!moving)
                return 1;
            if (t === "zoom" && name !== frontName)
                return 1.12 - 0.12 * p;
            if (t === "zoomIn" && name !== frontName)
                return 0.86 + 0.14 * p;
            if (t === "zoomOut" && name !== frontName)
                return 1.10 - 0.10 * p;
            return 1;
        }
        function layerZ(name, moving, frontName) {
            return moving && name !== frontName ? 2 : 1;
        }
        function layerRotation(name, p, moving, frontName, t) {
            if (!moving)
                return 0;
            const incoming = name !== frontName;
            if (t === "flipLeft")
                return incoming ? -90 * (1 - p) : 90 * p;
            if (t === "flipRight")
                return incoming ? 90 * (1 - p) : -90 * p;
            if (t === "flipUp")
                return incoming ? 90 * (1 - p) : -90 * p;
            if (t === "flipDown")
                return incoming ? -90 * (1 - p) : 90 * p;
            return 0;
        }
        function imageX(name, p, moving, frontName, t) {
            if (t === "wipeRight" && moving && name !== frontName)
                return -layerX(name, p, moving, frontName, t);
            return 0;
        }
        function imageY(name, p, moving, frontName, t) {
            if (t === "wipeBottom" && moving && name !== frontName)
                return -layerY(name, p, moving, frontName, t);
            return 0;
        }
        function pickType() {
            lastType = "fade";
            return "fade";
        }
        function crossfade(url) {
            if (!url)
                return;
            if (transitioning) {
                queuedUrl = url;
                return;
            }
            if (url === currentUrl) {
                queuedUrl = "";
                return;
            }
            pendingUrl = url;
            pendingLayer = front === "A" ? "B" : "A";
            const image = pendingLayer === "A" ? imgA : imgB;
            image.source = url;
            if (image.status === Image.Ready)
                Qt.callLater(() => backdrop.imageReady(backdrop.pendingLayer));
        }
        function imageReady(which) {
            if (transitioning || !pendingUrl || which !== pendingLayer)
                return;
            transitionType = pickType();
            transitionProgress = 0;
            transitioning = true;
            progressAnim.restart();
        }
        function finishTransition() {
            const newFront = front === "A" ? "B" : "A";
            front = newFront;
            currentUrl = pendingUrl;
            pendingUrl = "";
            pendingLayer = "";
            transitioning = false;
            transitionProgress = 0;
            if (queuedUrl && queuedUrl !== currentUrl) {
                const next = queuedUrl;
                queuedUrl = "";
                Qt.callLater(() => backdrop.crossfade(next));
            } else {
                queuedUrl = "";
            }
        }

        Rectangle {
            id: stage
            anchors.fill: parent
            clip: true
            color: "transparent"
            Rectangle {
                id: layerA
                clip: true
                color: "transparent"
                width: backdrop.layerWidth("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                height: backdrop.layerHeight("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                x: backdrop.layerX("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                y: backdrop.layerY("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                opacity: backdrop.layerOpacity("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                transform: Rotation {
                    origin.x: layerA.width / 2
                    origin.y: layerA.height / 2
                    axis.x: (backdrop.transitionType === "flipUp" || backdrop.transitionType === "flipDown") ? 1 : 0
                    axis.y: (backdrop.transitionType === "flipLeft" || backdrop.transitionType === "flipRight") ? 1 : 0
                    axis.z: 0
                    angle: backdrop.layerRotation("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                }
                scale: backdrop.layerScale("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                z: backdrop.layerZ("A", backdrop.transitioning, backdrop.front)
                visible: backdrop.layerVisible("A", backdrop.transitioning, backdrop.front)
                Image {
                    id: imgA
                    width: backdrop.width
                    height: backdrop.height
                    x: backdrop.imageX("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                    y: backdrop.imageY("A", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: Math.round(root.width * root.backdropScale * (Screen.devicePixelRatio || 1))
                    sourceSize.height: Math.round(root.height * root.backdropScale * (Screen.devicePixelRatio || 1))
                    mipmap: true
                    onStatusChanged: if (status === Image.Ready)
                        backdrop.imageReady("A")
                }
            }
            Rectangle {
                id: layerB
                clip: true
                color: "transparent"
                width: backdrop.layerWidth("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                height: backdrop.layerHeight("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                x: backdrop.layerX("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                y: backdrop.layerY("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                opacity: backdrop.layerOpacity("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                transform: Rotation {
                    origin.x: layerB.width / 2
                    origin.y: layerB.height / 2
                    axis.x: (backdrop.transitionType === "flipUp" || backdrop.transitionType === "flipDown") ? 1 : 0
                    axis.y: (backdrop.transitionType === "flipLeft" || backdrop.transitionType === "flipRight") ? 1 : 0
                    axis.z: 0
                    angle: backdrop.layerRotation("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                }
                scale: backdrop.layerScale("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                z: backdrop.layerZ("B", backdrop.transitioning, backdrop.front)
                visible: backdrop.layerVisible("B", backdrop.transitioning, backdrop.front)
                Image {
                    id: imgB
                    width: backdrop.width
                    height: backdrop.height
                    x: backdrop.imageX("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                    y: backdrop.imageY("B", backdrop.transitionProgress, backdrop.transitioning, backdrop.front, backdrop.transitionType)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: Math.round(root.width * root.backdropScale * (Screen.devicePixelRatio || 1))
                    sourceSize.height: Math.round(root.height * root.backdropScale * (Screen.devicePixelRatio || 1))
                    mipmap: true
                    onStatusChanged: if (status === Image.Ready)
                        backdrop.imageReady("B")
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.26
        }
        NumberAnimation {
            id: progressAnim
            target: backdrop
            property: "transitionProgress"
            from: 0
            to: 1
            duration: Motion.duration(260)
            easing.type: Easing.OutQuart
            onFinished: backdrop.finishTransition()
        }
        Component.onCompleted: {
            currentUrl = root.url(root.currentPath);
            imgA.source = currentUrl;
        }
    }

    Connections {
        target: root
        function onSelectedPathChanged() {
            if (!root.selectedPath)
                return;
            backdrop.crossfade(root.url(root.selectedPath));
            root.updatePreloads();
            if (root.picked || root.selectedPath === root.currentPath)
                paletteTimer.restart();
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    FocusScope {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.close()
        Keys.onReturnPressed: {
            if (root.selectedPath)
                root.choose(root.selectedPath, true);
            root.close();
        }
        Keys.onEnterPressed: {
            if (root.selectedPath)
                root.choose(root.selectedPath, true);
            root.close();
        }
        Keys.onLeftPressed: root.move(-1)
        Keys.onRightPressed: root.move(1)
        Keys.onDownPressed: search.forceActiveFocus()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Home) {
                if (!root.stepAnim.running && root.filteredWalls.length)
                    root.choose(root.filteredWalls[0].path, true);
                keys.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_End) {
                if (!root.stepAnim.running && root.filteredWalls.length)
                    root.choose(root.filteredWalls[root.filteredWalls.length - 1].path, true);
                keys.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
                search.forceActiveFocus();
                event.accepted = true;
            } else if (event.key === Qt.Key_Space) {
                root.shuffle();
                event.accepted = true;
            }
        }
    }

    Image {
        id: preloadPrev1
        visible: false
        asynchronous: true
        cache: true
        sourceSize.width: Math.round(root.width * root.backdropScale)
        sourceSize.height: Math.round(root.height * root.backdropScale)
    }
    Image {
        id: preloadNext1
        visible: false
        asynchronous: true
        cache: true
        sourceSize.width: Math.round(root.width * root.backdropScale)
        sourceSize.height: Math.round(root.height * root.backdropScale)
    }
    Image {
        id: preloadPrev2
        visible: false
        asynchronous: true
        cache: true
        sourceSize.width: Math.round(root.width * root.backdropScale)
        sourceSize.height: Math.round(root.height * root.backdropScale)
    }
    Image {
        id: preloadNext2
        visible: false
        asynchronous: true
        cache: true
        sourceSize.width: Math.round(root.width * root.backdropScale)
        sourceSize.height: Math.round(root.height * root.backdropScale)
    }

    Item {
        id: carousel
        anchors.fill: parent
        opacity: root.ready ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.duration(160)
                easing.type: Easing.OutCubic
            }
        }
        Repeater {
            model: ringModel
            delegate: Item {
                id: slot
                required property int index
                required property int wallIndex
                readonly property var wall: (wallIndex >= 0 && wallIndex < root.filteredWalls.length) ? root.filteredWalls[wallIndex] : null
                readonly property real angle: index * root.stepAngle + root.carouselPhase
                readonly property real relativeAngle: {
                    const a = (angle + 180) % 360;
                    return (a < 0 ? a + 360 : a) - 180;
                }
                readonly property real distance: Math.abs(relativeAngle)
                width: root.cardWidth
                height: root.cardHeight
                x: root.width / 2 + Math.sin(relativeAngle * Math.PI / 180) * root.carouselRadius - width / 2
                y: (root.height - height) / 2
                z: 10000 - distance
                visible: distance < 80 && wall !== null
                ClippingRectangle {
                    id: card
                    anchors.fill: parent
                    radius: 16
                    color: Theme.surface
                    transform: Rotation {
                        origin.x: card.width / 2
                        origin.y: card.height / 2
                        axis {
                            x: 0
                            y: 1
                            z: 0
                        }
                        angle: -slot.relativeAngle
                    }
                    scale: Math.max(0.62, 1 - (slot.distance / root.stepAngle) * 0.07)
                    opacity: Math.max(0.88, 1 - (slot.distance / root.stepAngle) * 0.04)
                    Image {
                        id: thumb
                        anchors.fill: parent
                        source: slot.wall ? slot.wall.url : ""
                        sourceSize.width: 360
                        sourceSize.height: 240
                        asynchronous: !(slot.wall && slot.wall.cached)
                        fillMode: Image.PreserveAspectCrop
                        cache: true
                    }
                    Image {
                        anchors.fill: parent
                        source: slot.distance < 22 && thumb.status === Image.Ready && slot.wall ? root.url(slot.wall.path) : ""
                        sourceSize.width: Math.round(root.cardWidth * 1.5)
                        sourceSize.height: Math.round(root.cardHeight * 1.5)
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        cache: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Motion.duration(180)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "#000000"
                        opacity: Math.min(0.42, (slot.distance / root.stepAngle) * 0.18)
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: event => {
                            if (!slot.wall)
                                return;
                            if (event.button === Qt.RightButton)
                                root.toggleFavourite(slot.wall.path);
                            else if (!root.stepAnim.running) {
                                root.choose(slot.wall.path, true);
                                keys.forceActiveFocus();
                            }
                        }
                        onDoubleClicked: if (slot.wall)
                            root.close()
                    }
                }
            }
        }
        WheelHandler {
            onWheel: event => {
                const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                if (delta !== 0)
                    root.move(delta > 0 ? -1 : 1);
            }
        }
    }

    Item {
        id: options
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        width: optionsColumn.implicitWidth
        height: optionsColumn.implicitHeight
        opacity: optionsHover.hovered ? 1 : 0.92
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.duration(140)
                easing.type: Easing.OutCubic
            }
        }
        HoverHandler {
            id: optionsHover
        }
        Rectangle {
            anchors.fill: optionsColumn
            anchors.margins: -12
            radius: 18
            color: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, Theme.isLight ? 0.93 : 0.84)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.isLight ? 0.26 : 0.20)
        }
        Column {
            id: optionsColumn
            spacing: 10
            Row {
                spacing: 8
                Field {
                    id: search
                    width: 250
                    placeholderText: "Search wallpapers…"
                    Accessible.name: "Search wallpapers"
                    onTextEdited: searchDebounce.restart()
                    Keys.onEscapePressed: {
                        if (text.length) {
                            searchDebounce.stop();
                            text = "";
                            root.query = "";
                            root.relocate();
                        } else
                            keys.forceActiveFocus();
                    }
                    Keys.onDownPressed: keys.forceActiveFocus()
                }
                Choice {
                    width: 220
                    value: root.collection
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
                    ].concat(root.folders.map(f => ({
                                label: f === "." ? "Main folder" : f,
                                value: "folder:" + f
                            })))
                    onChosen: value => {
                        root.cancelPending();
                        root.collection = value;
                        Qt.callLater(() => {
                            root.relocate();
                            keys.forceActiveFocus();
                        });
                    }
                }
            }
            Row {
                spacing: 8
                ActionButton {
                    symbol: "restart"
                    tooltip: "Shuffle · Space"
                    onClicked: {
                        root.shuffle();
                        keys.forceActiveFocus();
                    }
                }
                ActionButton {
                    symbol: "left"
                    tooltip: "Revert to the wallpaper you opened with"
                    enabled: root.selectedPath !== root.originalWallpaper
                    onClicked: {
                        root.revert();
                        keys.forceActiveFocus();
                    }
                }
                ActionButton {
                    symbol: "close"
                    tooltip: "Close · Escape"
                    onClicked: root.close()
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        width: Math.max(160, parent.width - 80)
        visible: root.filteredWalls.length === 0
        text: !root.catalogueLoaded ? "Loading wallpaper library…" : root.libraryError ? root.libraryError : root.query.length ? "No matching wallpapers." : root.collection === "favourites" ? "No favourites yet. Choose another folder, then right-click a wallpaper to add it." : "No wallpapers in this folder."
        color: Theme.subtext
        font.family: Theme.font
        font.pixelSize: 13
        opacity: 0.75
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }
    Rectangle {
        id: introCover
        anchors.fill: parent
        z: 100000
        color: Theme.bg
        opacity: root.introFade
        visible: root.visible
    }
}
