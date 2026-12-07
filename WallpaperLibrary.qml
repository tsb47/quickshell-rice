pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "."

// One wallpaper catalogue, cache and import path for the stage grid, the
// standalone carousel and the picker. Views only own presentation.
Singleton {
    id: root
    property var walls: []
    property bool loaded: false
    property bool loading: false
    property bool importing: false
    property string error: ""
    property var lastImport: ({})
    readonly property string helper: Quickshell.env("RICE_STAGE_HELPER") || Paths.helper("rice-stage")
    readonly property string cacheRoot: Paths.cache + "/rice"
    readonly property string catalogueCachePath: cacheRoot + "/wallpapers.json"

    function refresh(force) {
        if (root.loading)
            return;
        // The cache paints instantly; the scan still runs on open so changes
        // outside Stage (imports, external files) are picked up.
        root.loading = true;
        scan.running = true;
    }
    function generateThumbnails() {
        if (!thumbs.running)
            thumbs.running = true;
    }
    function importFiles(paths) {
        if (root.importing)
            return;
        root.importing = true;
        root.lastImport = ({});
        importer.command = ["python3", root.helper, paths ? "import-files" : "import-wallpapers"];
        if (paths)
            importer.command = importer.command.concat([JSON.stringify(paths)]);
        importer.running = true;
    }
    FileView {
        path: root.catalogueCachePath
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (root.loaded)
                return;
            try {
                const value = JSON.parse(text());
                if (Array.isArray(value)) {
                    root.walls = value;
                    root.loaded = true;
                }
            } catch (e) {}
        }
    }
    Process {
        id: scan
        command: ["/usr/bin/python3", root.helper, "wallpapers"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    const value = JSON.parse(text);
                    if (Array.isArray(value)) {
                        root.walls = value;
                        root.loaded = true;
                        root.error = "";
                    } else {
                        root.error = value.message || "Could not load the wallpaper library.";
                    }
                } catch (e) {
                    root.error = "Could not load the wallpaper library.";
                }
            }
        }
        onExited: {
            root.loading = false;
            if (!root.loaded && root.error.length === 0)
                root.error = "Could not read the wallpaper library. Try Refresh.";
        }
    }
    Process {
        id: thumbs
        command: ["python3", root.helper, "thumbnails"]
        onExited: root.refresh(true)
    }
    Process {
        id: importer
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                try {
                    root.lastImport = JSON.parse(text);
                    if (root.lastImport.ok && !root.lastImport.cancelled)
                        root.refresh(true);
                } catch (e) {
                    root.lastImport = {
                        ok: false,
                        message: "Could not import images"
                    };
                }
            }
        }
        onExited: root.importing = false
    }
}
