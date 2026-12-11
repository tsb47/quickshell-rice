.pragma library

// Single registry for settings pages. The shell IPC whitelist, the stage tab
// strip, the system navigation and the launcher search all read this file.
var systemPageRows = [
    {id:"health",label:"Desktop health",keywords:"services diagnostics errors automation restart memory"},
    {id:"agenda",label:"Calendar agenda",keywords:"calendar events appointments schedule"},
    {id:"appearance",label:"Desktop design",keywords:"appearance theme runner launcher"},
    {id:"display",label:"Screen setup",keywords:"display monitor screens dock external multiple resolution refresh rate scaling brightness night light warm warmth sunset sunrise orientation arrangement position"},
    {id:"sound",label:"Sound",keywords:"audio headphones volume microphone mixer routing profiles music calls"},
    {id:"dictation",label:"Dictation",keywords:"speech voice typing transcription"},
    {id:"network",label:"Network",keywords:"wifi wi-fi ethernet vpn internet password"},
    {id:"notifications",label:"Notifications",keywords:"alerts dnd quiet history app rules"},
    {id:"bluetooth",label:"Bluetooth",keywords:"pair devices headset keyboard mouse"},
    {id:"power",label:"Power",keywords:"battery balanced performance saver sleep shutdown restart"},
    {id:"lock",label:"Lock & sleep",keywords:"idle timeout hyprlock security sleep suspend dpms screen off"},
    {id:"agents",label:"Agents",keywords:"opencode ai coding agent usage limits models crash instructions"},
    {id:"terminal",label:"Terminal",keywords:"drop-down dropdown opacity fastfetch shell"},
    {id:"shortcuts",label:"Keyboard shortcuts",keywords:"keys bindings help"},
    {id:"about",label:"System monitor",keywords:"cpu memory temperature storage"}
];

// Order is the stage tab strip order.
var designPages = [
    {id:"wallpaper",label:"Wallpapers",keywords:"background images favourites folders preview"},
    {id:"colours",label:"Wallpaper colours",keywords:"palette accent theme"},
    {id:"look",label:"Window appearance",keywords:"gaps borders rounding corner link radius drawers menus bar settings opacity blur shadows"},
    {id:"bar",label:"Bar & islands",keywords:"capsules layout modules widgets workspaces clock spacing"},
    {id:"drawers",label:"Edge drawers",keywords:"popin edge drawer handles media power settings motion delay transparency blur"},
    {id:"launcher",label:"Rice Runner",keywords:"launcher runner applications search fuzzel drun prefixes providers files settings clipboard commands calculator windows theme style toggle"},
    {id:"styles",label:"Styles & fonts",keywords:"clock calendar time date launcher typography"},
    {id:"widgets",label:"Desktop widgets",keywords:"notes clock calendar resize arrange"},
    {id:"animations",label:"Motion",keywords:"animations speed easing reduced motion transitions"},
    {id:"history",label:"Presets & history",keywords:"undo restore import export defaults"}
];

var pages = systemPageRows.concat(designPages.map(function (page) {
    return { id: "design:" + page.id, label: page.label, keywords: page.keywords, design: true };
}));

var modulePages = {
    audio:"sound", battery:"power", power:"power", network:"network",
    bluetooth:"bluetooth", notifications:"notifications", dictation:"dictation",
    terminal:"terminal", system:"about", display:"display", help:"shortcuts",
    settings:"display", stage:"display", agent:"agents"
};

function search(query) {
    var q = query.trim().toLowerCase();
    return pages.filter(function (page) { return q ? (page.label + " " + page.keywords).toLowerCase().indexOf(q) >= 0 : !page.design; });
}
function systemPagesList(query) {
    var q = query.trim().toLowerCase();
    return systemPageRows.filter(function (page) {
        if (page.id === "appearance") return false;
        return q ? (page.label + " " + page.keywords).toLowerCase().indexOf(q) >= 0 : true;
    });
}
function systemPages(query) { return systemPagesList(query); }
function systemPageIds() { return systemPageRows.map(function (page) { return page.id; }); }
function designIds() { return designPages.map(function (page) { return page.id; }); }
function designTabs() { return designPages.map(function (page) { return { id: page.id, label: page.label }; }); }
function hasDesign(id) { return designIds().indexOf(id) >= 0; }
function hasSystem(id) { return systemPageIds().indexOf(id) >= 0; }
function pageForModule(id) { return modulePages[id] || ""; }
