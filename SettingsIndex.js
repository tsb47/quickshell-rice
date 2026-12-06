.pragma library
var pages = [
    {id:"health",label:"Desktop health",keywords:"services diagnostics errors automation restart memory"},
    {id:"agenda",label:"Calendar agenda",keywords:"calendar events appointments schedule"},
    {id:"appearance",label:"Desktop design",keywords:"appearance theme runner launcher"},
    {id:"display",label:"Screen setup",keywords:"display monitor screens dock external multiple resolution refresh rate scaling brightness orientation arrangement position"},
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
    {id:"about",label:"System monitor",keywords:"cpu memory temperature storage"},
    {id:"design:wallpaper",label:"Wallpapers",keywords:"background images favourites folders preview",design:true},
    {id:"design:launcher",label:"Rice Runner",keywords:"launcher runner applications search fuzzel drun prefixes providers files settings clipboard commands calculator windows theme style toggle",design:true},
    {id:"design:colours",label:"Wallpaper colours",keywords:"palette accent theme",design:true},
    {id:"design:look",label:"Window appearance",keywords:"gaps borders rounding opacity blur shadows",design:true},
    {id:"design:bar",label:"Bar & islands",keywords:"capsules layout modules widgets workspaces clock spacing",design:true},
    {id:"design:styles",label:"Styles & fonts",keywords:"clock calendar time date launcher typography",design:true},
    {id:"design:widgets",label:"Desktop widgets",keywords:"notes clock calendar resize arrange",design:true},
    {id:"design:drawers",label:"Edge drawers",keywords:"popin edge drawer handles media power settings motion delay transparency blur",design:true},
    {id:"design:animations",label:"Motion",keywords:"animations speed easing reduced motion transitions",design:true},
    {id:"design:history",label:"Presets & history",keywords:"undo restore import export defaults",design:true}
];
function search(query) {
    var q=query.trim().toLowerCase();
    return pages.filter(function(p){return q?(p.label+" "+p.keywords).toLowerCase().indexOf(q)>=0:!p.design;});
}
function systemPages(query) {
    var q=query.trim().toLowerCase();
    return pages.filter(function(p){
        if (p.design || p.id === "appearance") return false;
        return q ? (p.label+" "+p.keywords).toLowerCase().indexOf(q)>=0 : true;
    });
}
