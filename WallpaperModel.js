.pragma library

function url(path) {
    return path ? "file://" + String(path).split("/").map(encodeURIComponent).join("/") : "";
}

function folders(walls) {
    return Array.from(new Set((walls || []).map(w => w.folder))).sort();
}

function recentRank(path, preferences, currentPath) {
    const recent = (preferences && preferences.wallpaper_recent) || [];
    const index = recent.indexOf(path);
    return path === currentPath ? -1 : index < 0 ? 100000 : index;
}

// Shared filtering/sorting for the carousel and the grid picker.
function filter(walls, query, collection, preferences, currentPath) {
    const q = String(query || "").toLowerCase();
    const group = String(collection || "all");
    const prefs = preferences || ({});
    const favourites = prefs.wallpaper_favourites || [];
    const recent = prefs.wallpaper_recent || [];
    const list = (walls || []).filter(w => {
        const haystack = (w.name + " " + w.filename + " " + w.folder).toLowerCase();
        if (haystack.indexOf(q) < 0) return false;
        return group === "all"
            || (group === "favourites" && favourites.indexOf(w.path) >= 0)
            || (group === "recent" && recent.indexOf(w.path) >= 0)
            || (group.indexOf("folder:") === 0 && w.folder === group.slice(7));
    });
    list.sort((a, b) => prefs.wallpaper_sort === "newest"
        ? b.modified - a.modified || a.name.localeCompare(b.name)
        : prefs.wallpaper_sort === "recent"
            ? recentRank(a.path, prefs, currentPath) - recentRank(b.path, prefs, currentPath) || a.name.localeCompare(b.name)
            : a.name.localeCompare(b.name));
    return list;
}

function favourite(preferences, path) {
    const list = (preferences && preferences.wallpaper_favourites) || [];
    return list.indexOf(path) >= 0;
}

function toggled(preferences, path) {
    const list = Array.from((preferences && preferences.wallpaper_favourites) || []);
    const index = list.indexOf(path);
    if (index >= 0) list.splice(index, 1);
    else list.push(path);
    return list;
}
