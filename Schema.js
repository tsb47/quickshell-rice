.pragma library
var barTypes = ["workspaces", "title", "clock", "audio", "network", "bluetooth", "battery", "display", "notifications", "agent", "stage", "power", "weather", "dictation", "media", "system", "terminal", "help", "settings"];
var desktopTypes = ["clock", "calendar", "system", "battery", "media", "note", "ryoku"];
var names = {workspaces:"Workspaces", title:"Window title", clock:"Clock", audio:"Sound", dictation:"Dictation", network:"Network", bluetooth:"Bluetooth", battery:"Battery", weather:"Weather", display:"Display", notifications:"Notifications", media:"Now playing", system:"System monitor", terminal:"Drop-down terminal", help:"Shortcut help", settings:"Settings", stage:"Stage & settings", power:"Power", agent:"Agents", calendar:"Calendar", note:"Note"};
// Generated from rice_settings.py by tools/gen_schema.py. Do not edit by hand.
var defaults = {
    "wallpaper": "",
    "gaps_in": 6,
    "gaps_out": 12,
    "border_size": 2,
    "rounding": 10,
    "link_rounding": true,
    "ui_radius": 12,
    "opacity": 1.0,
    "inactive_opacity": 0.96,
    "blur": false,
    "bar_visible": true,
    "bar_density": "comfortable",
    "bar_title": true,
    "bar_modules": [
        "audio",
        "network",
        "bluetooth",
        "battery",
        "notifications",
        "power"
    ],
    "shadows": true,
    "blur_size": 4,
    "blur_passes": 1,
    "bar_style": "floating",
    "bar_position": "top",
    "bar_height": 38,
    "bar_radius": 12,
    "bar_hover_style": "soft",
    "bar_margin_x": 12,
    "bar_margin_y": 8,
    "bar_opacity": 1,
    "bar_background": "#1f2335",
    "bar_accent": "#7aa2f7",
    "panel_opacity": 0.82,
    "edge_drawers": true,
    "glass_blur": true,
    "edge_drawer_delay": 220,
    "edge_drawer_motion": 1.0,
    "edge_drawer_handles": true,
    "edge_drawer_settings": true,
    "edge_drawer_media": true,
    "edge_drawer_power": true,
    "edge_drawer_width": 356,
    "edge_drawer_media_height": 272,
    "bar_font_size": 13,
    "bar_icon_size": 18,
    "bar_spacing": 2,
    "bar_layout": {
        "left": [
            "stage",
            "workspaces",
            "title"
        ],
        "center": [
            "clock",
            "weather"
        ],
        "right": [
            "audio",
            "dictation",
            "network",
            "bluetooth",
            "display",
            "battery",
            "notifications",
            "agent",
            "terminal",
            "help",
            "power"
        ]
    },
    "desktop_visible": true,
    "desktop_widgets": [],
    "desktop_grid": false,
    "desktop_grid_size": 40,
    "monitor_interval": 3,
    "display_auto_profiles": false,
    "animations_enabled": true,
    "animation_duration": 160,
    "animation_curve": "quick",
    "window_animation": "popin",
    "workspace_animation": "slidefade",
    "animate_windows": true,
    "animate_workspaces": true,
    "animate_layers": true,
    "animate_fade": true,
    "animate_ui": true,
    "dropdown_width": 85,
    "dropdown_height": 50,
    "dropdown_edge": "top",
    "dropdown_opacity": 0.95,
    "fetch_enabled": true,
    "fetch_compact": true,
    "lock_minutes": 15,
    "dpms_minutes": 5,
    "suspend_minutes": 30,
    "lock_style": "quiet-glass",
    "agent_default": "opencode",
    "agent_refresh_minutes": 15,
    "agent_workdir": "$HOME",
    "agent_show_local_models": true,
    "agent_local_model": "llama3.2:3b",
    "theme_auto": true,
    "theme_mode": "auto",
    "theme_variant": "tonal",
    "theme_source": 0,
    "nightlight_enabled": false,
    "nightlight_mode": "off",
    "nightlight_temperature": 3500,
    "theme_bar_override": false,
    "theme_font_override": false,
    "ui_font_family": "Noto Sans",
    "ui_font_size": 11,
    "mono_font_family": "JetBrainsMono Nerd Font",
    "launcher_style": "comfortable",
    "launcher_theme": "wallpaper",
    "launcher_position": "center",
    "launcher_font": "mono",
    "calendar_style": "month",
    "calendar_theme": "filled",
    "calendar_week_start": "monday",
    "bar_padding": 6,
    "bar_group_gap": 12,
    "bar_border": 1,
    "bar_window_gap": 4,
    "bar_link_windows": true,
    "bar_all_monitors": true,
    "bar_hide_fullscreen": true,
    "wallpaper_duration": 600,
    "wallpaper_outputs": {},
    "wallpaper_favourites": [],
    "wallpaper_recent": [],
    "audio_auto_headphones": true,
    "power_auto_low_battery": false,
    "power_reduce_on_battery": true,
    "bar_island_mode": "groups",
    "workspace_names": {},
    "recent_colours": [],
    "bar_clock_centered": true,
    "bar_autohide": false,
    "bar_hide_delay": 700,
    "launcher_link_geometry": true,
    "launcher_icons": true,
    "launcher_counter": true,
    "launcher_match": "fzf",
    "launcher_custom_size": false,
    "launcher_width": 48,
    "launcher_rows": 10,
    "launcher_backend": "native",
    "launcher_scope": "all",
    "launcher_providers": {
        "apps": true,
        "windows": true,
        "files": true,
        "settings": true,
        "actions": true,
        "web": true,
        "calc": true,
        "clipboard": true,
        "commands": true
    },
    "launcher_web_engine": "ddg",
    "launcher_show_recent_files": true,
    "launcher_max_results": 10,
    "launcher_max_files": 24,
    "launcher_prewarm": true,
    "launcher_command_confirm": false,
    "launcher_history_limit": 50,
    "launcher_opacity": 0.97,
    "launcher_hidden_apps": [],
    "launcher_pinned_apps": [],
    "launcher_show_hints": true,
    "wallpaper_thumbnail_size": 200,
    "wallpaper_sort": "name",
    "wallpaper_apply_mode": "instant",
    "wallpaper_fit": "crop",
    "bar_widget_settings": {
        "workspaces": {
            "priority": 90,
            "visibility": "keep",
            "style": "minimal",
            "base": 4
        },
        "clock": {
            "priority": 100,
            "visibility": "keep",
            "style": "digital",
            "format24": false,
            "showDate": false,
            "seconds": false,
            "zone": "local",
            "weekNumbers": false
        },
        "audio": {
            "priority": 80,
            "percentage": true,
            "step": 5,
            "maxWidth": 120
        },
        "battery": {
            "priority": 75,
            "percentage": true,
            "remaining": false,
            "maxWidth": 160
        },
        "dictation": {
            "priority": 70,
            "maxWidth": 120
        },
        "power": {
            "priority": 65
        },
        "notifications": {
            "priority": 60,
            "maxWidth": 120
        },
        "agent": {
            "priority": 35,
            "visibility": "auto",
            "display": "icon",
            "maxWidth": 160
        },
        "network": {
            "priority": 50,
            "name": true,
            "maxWidth": 120
        },
        "bluetooth": {
            "priority": 45,
            "count": true,
            "maxWidth": 120
        },
        "system": {
            "priority": 25,
            "metric": "both",
            "maxWidth": 120
        },
        "weather": {
            "priority": 55,
            "unit": "",
            "location": "",
            "refreshMinutes": 15,
            "showTemperature": true,
            "maxWidth": 120
        },
        "display": {
            "priority": 50,
            "visibility": "keep"
        },
        "terminal": {
            "priority": 20
        },
        "media": {
            "priority": 15,
            "artist": false,
            "maxWidth": 120
        },
        "title": {
            "priority": 10,
            "maxWidth": 180,
            "titleMode": "title",
            "sortMode": "workspace",
            "groupWorkspaces": true,
            "includeSpecial": false,
            "showApp": true,
            "showWorkspace": true,
            "showClose": true,
            "showActive": true,
            "scope": "all"
        },
        "stage": {
            "priority": 95
        },
        "settings": {
            "priority": 5
        },
        "help": {
            "priority": 0
        }
    }
};
names.ryoku = "Ryoku widget";
function clone(value) { return JSON.parse(JSON.stringify(value)); }
function normalize(value) {
    var result = Object.assign(clone(defaults), value || {});
    if (!value || !value.bar_layout) {
        result.bar_layout = clone(defaults.bar_layout);
        if (value && Array.isArray(value.bar_modules)) result.bar_layout.right = value.bar_modules.slice();
        if (result.bar_layout.right.indexOf("terminal") < 0) result.bar_layout.right.splice(Math.max(0,result.bar_layout.right.indexOf("power")),0,"terminal","help");
        if (value && value.bar_title === false) result.bar_layout.left = ["workspaces"];
    }
    var seen = [];
    ["left","center","right"].forEach(function(zone) {
        var list = result.bar_layout[zone];
        result.bar_layout[zone] = Array.isArray(list) ? list.filter(function(id) {
            if (barTypes.indexOf(id) < 0 || seen.indexOf(id) >= 0) return false;
            seen.push(id); return true;
        }) : [];
    });
    var options = clone(defaults.bar_widget_settings);
    Object.keys(result.bar_widget_settings || {}).forEach(function(id) { options[id] = Object.assign(options[id] || {}, result.bar_widget_settings[id]); });
    result.bar_widget_settings = options;
    var providers = clone(defaults.launcher_providers);
    if (result.launcher_providers && typeof result.launcher_providers === "object") {
        Object.keys(result.launcher_providers).forEach(function(id) {
            if (Object.prototype.hasOwnProperty.call(providers, id)) providers[id] = result.launcher_providers[id] !== false;
        });
    }
    result.launcher_providers = providers;
    ["launcher_hidden_apps", "launcher_pinned_apps"].forEach(function(key) {
        result[key] = Array.isArray(result[key]) ? Array.from(new Set(result[key].filter(function(value) { return typeof value === "string"; }))) : [];
    });
    if (["all", "apps"].indexOf(result.launcher_scope) < 0) result.launcher_scope = "all";
    if (["native", "fuzzel"].indexOf(result.launcher_backend) < 0) result.launcher_backend = "native";
    if (["auto", "center", "top"].indexOf(result.launcher_position) < 0) result.launcher_position = "center";
    result.launcher_max_results = Math.round(Math.max(4, Math.min(30, Number(result.launcher_max_results) || 10)));
    result.launcher_max_files = Math.round(Math.max(8, Math.min(60, Number(result.launcher_max_files) || 24)));
    result.launcher_history_limit = Math.round(Math.max(10, Math.min(500, Number(result.launcher_history_limit) || 50)));
    result.launcher_opacity = Math.max(0.55, Math.min(1, Number(result.launcher_opacity) || 0.97));
    result.panel_opacity = Math.max(0.35, Math.min(0.95, Number(result.panel_opacity) || 0.82));
    result.edge_drawers = result.edge_drawers !== false;
    result.glass_blur = result.glass_blur !== false;
    result.edge_drawer_delay = Math.round(Math.max(80, Math.min(600, Number(result.edge_drawer_delay) || 220)));
    result.edge_drawer_motion = Math.max(0.6, Math.min(1.5, Number(result.edge_drawer_motion) || 1.0));
    result.edge_drawer_width = Math.round(Math.max(320, Math.min(480, Number(result.edge_drawer_width) || 356)));
    result.edge_drawer_media_height = Math.round(Math.max(260, Math.min(360, Number(result.edge_drawer_media_height) || 272)));
    ["edge_drawer_handles", "edge_drawer_settings", "edge_drawer_media", "edge_drawer_power"].forEach(function(key) {
        result[key] = result[key] !== false;
    });
    if (value && value.nightlight_mode === undefined && value.nightlight_enabled === true) result.nightlight_mode = "on";
    if (["off", "on", "auto"].indexOf(result.nightlight_mode) < 0) result.nightlight_mode = "off";
    result.nightlight_enabled = result.nightlight_enabled === true;
    result.nightlight_temperature = Math.round(Math.max(1000, Math.min(6500, Number(result.nightlight_temperature) || 3500)));
    ["launcher_show_recent_files", "launcher_prewarm", "launcher_command_confirm", "launcher_show_hints"].forEach(function(key) {
        result[key] = result[key] === true;
    });
    result.desktop_widgets = Array.isArray(result.desktop_widgets) ? result.desktop_widgets.filter(function(w) {return desktopTypes.indexOf(w.type) >= 0;}) : [];
    return result;
}
function workspaceIds(workspaces, active, minimum) {
    var result = [];
    for (var i = 1; i <= minimum; i++) result.push(i);
    workspaces.forEach(function(w) {
        if (w.id > minimum && (w.id === active || w.occupied) && result.indexOf(w.id) < 0) result.push(w.id);
    });
    if (active > minimum && result.indexOf(active) < 0) result.push(active);
    return result.sort(function(a,b){return a-b;});
}
function newDesktop(type) {
    return {id:type+"-"+Date.now()+"-"+Math.floor(Math.random()*10000),type:type,monitor:"",x:0.06,y:0.08,
        width:type==="calendar"?300:280,height:type==="calendar"?300:type==="system"?200:160,
        settings:{background:"card",opacity:0.9,autoStrength:0.8,fontScale:1,autoStyle:false,format24:true,showDate:true,seconds:false,zone:"local",style:"digital",calendarStyle:"inherit",text:"Your note",showStorage:true,showTemperature:true}};
}
