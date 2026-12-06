import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import test from "node:test";
import assert from "node:assert/strict";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");

function load(file, names) {
    const source = readFileSync(join(ROOT, file), "utf8").replace(/^\.pragma library\s*/, "");
    const module = { exports: {} };
    const tail = names && names.length ? `\nObject.assign(module.exports, {${names.join(",")}});` : "";
    new Function("module", "exports", source + tail)(module, module.exports);
    return module.exports;
}

const Score = load("launcher/score.js", ["text", "matchScore", "index", "rank", "shortPath", "baseName", "parentPath"]);
const Prefix = load("launcher/prefix.js", ["modes", "prefixes", "meta", "route", "ids", "help", "hints"]);
const Calc = load("launcher/calc.js", ["evaluate", "looksNumeric", "parseQalc"]);
const Web = load("launcher/web.js", ["engines", "parseBang", "resolve"]);
const Wallpaper = load("WallpaperModel.js", ["url", "folders", "filter", "favourite", "toggled"]);
const Schema = load("Schema.js", ["defaults", "normalize", "newDesktop"]);
const Index = load("SettingsIndex.js", ["pages", "systemPages", "designIds", "designTabs", "pageForModule"]);
const Weather = load("WeatherModel.js", []);

test("score: matching and ranking", () => {
    assert.equal(Score.matchScore("Firefox", "fire"), 1);
    assert.ok(Score.matchScore("Firefox", "fox") < 4);
    assert.ok(Score.matchScore("Firefox", "ffx") < 99);
    assert.equal(Score.matchScore("Firefox", "zzz"), 99);
    const entries = [
        { id: "a", name: "Terminal" },
        { id: "b", name: "Files" },
        { id: "c", name: "File manager" }
    ];
    const indexed = Score.index(entries);
    const ranked = Score.rank(indexed, "file", {}, {}, {}, 2);
    assert.equal(ranked.length, 2);
    assert.ok(ranked.some(row => row.entry.id === "b" || row.entry.id === "c"));
    const pinned = Score.rank(indexed, "", { "app:b": 3 }, { b: true }, {}, 10);
    assert.equal(pinned[0].entry.id, "b");
    const hidden = Score.rank(indexed, "", {}, {}, { b: true }, 10);
    assert.ok(!hidden.some(row => row.entry.id === "b"));
});

test("score: empty query and paths", () => {
    assert.equal(Score.matchScore("Anything", ""), 0);
    assert.equal(Score.baseName("/home/tom/file.txt"), "file.txt");
    assert.equal(Score.parentPath("/home/tom/file.txt"), "/home/tom");
    assert.equal(Score.shortPath("/home/tom/file.txt", "/home/tom"), "~/file.txt");
});

test("prefix: routes, ids, help and hints", () => {
    assert.equal(Prefix.ids().length, 10);
    assert.equal(Prefix.hints().length, 8);
    assert.deepEqual(Prefix.route("@ wall"), { id: "files", prefix: "@", query: "wall" });
    assert.equal(Prefix.route("plain").id, "all");
    assert.equal(Prefix.meta("calc").label, "Calculator");
    assert.ok(Prefix.help("files").includes("fd"));
});

test("calc: evaluation and parsing", () => {
    assert.equal(Calc.evaluate("2 + 2"), "4");
    assert.equal(Calc.evaluate("2^10"), "1024");
    assert.equal(Calc.evaluate("(2+3)*4"), "20");
    assert.equal(Calc.evaluate("2/0"), null);
    assert.equal(Calc.evaluate("nonsense"), null);
    assert.equal(Calc.looksNumeric("12 km"), true);
    assert.equal(Calc.looksNumeric("km"), false);
    assert.equal(Calc.parseQalc("12 km = 7.456 mi\n7.456 mi"), "7.456 mi");
});

test("web: bangs and resolve", () => {
    assert.deepEqual(Web.parseBang("!gh quickshell"), { bang: "gh", query: "quickshell" });
    assert.equal(Web.resolve("hello", "ddg").engine.name, "DuckDuckGo");
    assert.equal(Web.resolve("!yt cats", "ddg").key, "yt");
    assert.ok(Web.resolve("rust", "ddg").url.includes("duckduckgo.com"));
});

test("wallpaper: filtering, sorting and favourites", () => {
    const walls = [
        { name: "Beta", filename: "b.jpg", folder: "A", path: "/b", modified: 2 },
        { name: "Alpha", filename: "a.jpg", folder: "B", path: "/a", modified: 1 }
    ];
    const prefs = { wallpaper_favourites: ["/b"], wallpaper_recent: ["/a"], wallpaper_sort: "name" };
    assert.deepEqual(Wallpaper.filter(walls, "", "all", prefs, "/a").map(w => w.path), ["/a", "/b"]);
    assert.deepEqual(Wallpaper.filter(walls, "bet", "all", prefs, "/a").map(w => w.path), ["/b"]);
    assert.deepEqual(Wallpaper.filter(walls, "", "favourites", prefs, "/a").map(w => w.path), ["/b"]);
    assert.deepEqual(Wallpaper.toggled(prefs, "/a"), ["/b", "/a"]);
    assert.equal(Wallpaper.favourite(prefs, "/b"), true);
    assert.deepEqual(Wallpaper.folders(walls), ["A", "B"]);
    assert.ok(Wallpaper.url("/a b").includes("a%20b"));
});

test("schema: defaults, normalization and new widgets", () => {
    assert.ok(Object.keys(Schema.defaults).length > 100);
    const normalized = Schema.normalize({ bar_layout: { left: ["clock", "clock", "nope"], center: [], right: [] } });
    assert.deepEqual(normalized.bar_layout.left, ["clock"]);
    const widget = Schema.newDesktop("clock");
    assert.equal(widget.monitor, "");
    assert.equal(widget.type, "clock");
});

test("settings index: registry consistency", () => {
    assert.equal(Index.pages.length, 25);
    assert.equal(Index.designIds().length, 10);
    assert.equal(Index.designTabs()[0].id, "wallpaper");
    assert.equal(Index.pageForModule("audio"), "sound");
    assert.ok(Index.systemPages("display").some(page => page.id === "display"));
});

test("weather model: units and formatting", () => {
    assert.equal(Weather.shouldUseImperial("", "en_NZ", "New Zealand"), false);
    assert.equal(Weather.shouldUseImperial("", "en_US", "United States"), true);
    assert.equal(Weather.formatTemp(12, false), "12°C");
    assert.equal(Weather.formatTemp(12, true), "12°F");
});
