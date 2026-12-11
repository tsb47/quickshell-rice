"""Single source of truth for rice settings defaults and validation.

Consumed by rice-stage (apply/get/schema) and mirrored into Schema.js by
tools/gen_schema.py. The module catalogue in bar-modules.json supplies the
per-module option defaults and is loaded here, so the generated QML defaults
and the persisted defaults cannot drift.
"""
import copy
import json
import math
import os
from pathlib import Path
import re
import tempfile

HOME = Path.home()
CONFIG_ROOT = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
CONFIG = CONFIG_ROOT / "rice/look.json"
IMAGE_SUFFIXES = {".jpg", ".jpeg", ".png", ".webp"}

MODULES = ["audio", "network", "bluetooth", "battery", "display", "notifications", "agent", "stage", "power", "weather"]
BAR_TYPES = ["workspaces", "title", "clock", *MODULES, "dictation", "media", "system", "terminal", "help", "settings"]
DESKTOP_TYPES = ["clock", "calendar", "system", "battery", "media", "note", "ryoku"]

# Global defaults. Per-module option defaults live in bar-modules.json and are
# injected by defaults().
BASE_DEFAULTS = {'wallpaper': '',
 'gaps_in': 6,
 'gaps_out': 12,
 'border_size': 2,
 'rounding': 10,
 'link_rounding': True,
 'ui_radius': 12,
 'opacity': 1.0,
 'inactive_opacity': 0.96,
 'blur': False,
 'bar_visible': True,
 'bar_density': 'comfortable',
 'bar_title': True,
 'bar_modules': ['audio', 'network', 'bluetooth', 'battery', 'notifications', 'power'],
 'shadows': True,
 'blur_size': 4,
 'blur_passes': 1,
 'bar_style': 'floating',
 'bar_position': 'top',
 'bar_height': 38,
 'bar_radius': 12,
 'bar_hover_style': 'soft',
 'bar_margin_x': 12,
 'bar_margin_y': 8,
 'bar_opacity': 1,
 'bar_background': '#1f2335',
 'bar_accent': '#7aa2f7',
 'panel_opacity': 0.82,
 'edge_drawers': True,
 'glass_blur': True,
 'edge_drawer_delay': 220,
 'edge_drawer_motion': 1.0,
 'edge_drawer_handles': True,
 'edge_drawer_settings': True,
 'edge_drawer_media': True,
 'edge_drawer_power': True,
 'edge_drawer_width': 356,
 'edge_drawer_media_height': 272,
 'bar_font_size': 13,
 'bar_icon_size': 18,
 'bar_spacing': 2,
 'bar_layout': {'left': ['stage', 'workspaces', 'title'],
                'center': ['clock', 'weather'],
                'right': ['audio',
                          'dictation',
                          'network',
                          'bluetooth',
                          'display',
                          'battery',
                          'notifications',
                          'agent',
                          'terminal',
                          'help',
                          'power']},
 'desktop_visible': True,
 'desktop_widgets': [],
 'desktop_grid': False,
 'desktop_grid_size': 40,
 'monitor_interval': 3,
 'display_auto_profiles': False,
 'animations_enabled': True,
 'animation_duration': 160,
 'animation_curve': 'quick',
 'window_animation': 'popin',
 'workspace_animation': 'slidefade',
 'animate_windows': True,
 'animate_workspaces': True,
 'animate_layers': True,
 'animate_fade': True,
 'animate_ui': True,
 'dropdown_width': 85,
 'dropdown_height': 50,
 'dropdown_edge': 'top',
 'dropdown_opacity': 0.95,
 'fetch_enabled': True,
 'fetch_compact': True,
 'lock_minutes': 15,
 'dpms_minutes': 5,
 'suspend_minutes': 30,
 'lock_style': 'quiet-glass',
 'agent_default': 'opencode',
 'agent_refresh_minutes': 15,
 'agent_workdir': '$HOME',
 'agent_show_local_models': True,
 'agent_local_model': 'llama3.2:3b',
 'theme_auto': True,
 'theme_mode': 'auto',
 'theme_variant': 'tonal',
 'theme_source': 0,
 'nightlight_enabled': False,
 'nightlight_mode': 'off',
 'nightlight_temperature': 3500,
 'theme_bar_override': False,
 'theme_font_override': False,
 'ui_font_family': 'Noto Sans',
 'ui_font_size': 11,
 'mono_font_family': 'JetBrainsMono Nerd Font',
 'launcher_style': 'comfortable',
 'launcher_theme': 'wallpaper',
 'launcher_position': 'center',
 'launcher_font': 'mono',
 'calendar_style': 'month',
 'calendar_theme': 'filled',
 'calendar_week_start': 'monday',
 'bar_padding': 6,
 'bar_group_gap': 12,
 'bar_border': 1,
 'bar_window_gap': 4,
 'bar_link_windows': True,
 'bar_all_monitors': True,
 'bar_hide_fullscreen': True,
 'wallpaper_duration': 600,
 'wallpaper_outputs': {},
 'wallpaper_favourites': [],
 'wallpaper_recent': [],
 'audio_auto_headphones': True,
 'power_auto_low_battery': False,
 'power_reduce_on_battery': True,
 'bar_island_mode': 'groups',
 'workspace_names': {},
 'recent_colours': [],
 'bar_clock_centered': True,
 'bar_autohide': False,
 'bar_hide_delay': 700,
 'launcher_link_geometry': True,
 'launcher_icons': True,
 'launcher_counter': True,
 'launcher_match': 'fzf',
 'launcher_custom_size': False,
 'launcher_width': 48,
 'launcher_rows': 10,
 'launcher_backend': 'native',
 'launcher_scope': 'all',
 'launcher_providers': {'apps': True,
                        'windows': True,
                        'files': True,
                        'settings': True,
                        'actions': True,
                        'web': True,
                        'calc': True,
                        'clipboard': True,
                        'commands': True},
 'launcher_web_engine': 'ddg',
 'launcher_show_recent_files': True,
 'launcher_max_results': 10,
 'launcher_max_files': 24,
 'launcher_prewarm': True,
 'launcher_command_confirm': False,
 'launcher_history_limit': 50,
 'launcher_opacity': 0.97,
 'launcher_hidden_apps': [],
 'launcher_pinned_apps': [],
 'launcher_show_hints': True,
 'wallpaper_thumbnail_size': 200,
 'wallpaper_sort': 'name',
 'wallpaper_apply_mode': 'instant',
 'wallpaper_fit': 'crop'}


def module_defaults():
    override = os.environ.get("RICE_MODULE_FILE")
    candidates = [
        Path(override) if override else None,
        CONFIG_ROOT / "quickshell/rice/bar-modules.json",
        Path(__file__).resolve().parent / "bar-modules.json",
    ]
    for path in candidates:
        if path and path.is_file():
            value = json.loads(path.read_text())
            return value if isinstance(value, dict) else {}
    raise FileNotFoundError("bar-modules.json is missing (looked in %s)" % ", ".join(str(p) for p in candidates if p))


def defaults():
    result = copy.deepcopy(BASE_DEFAULTS)
    result["bar_widget_settings"] = copy.deepcopy(module_defaults())
    return result


def read_config():
    try:
        value = json.loads(CONFIG.read_text())
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def clamp(value, low, high, fallback):
    try:
        number = float(value)
        return max(low, min(high, number)) if math.isfinite(number) else fallback
    except (ValueError, TypeError):
        return fallback


def clean(data):
    if not isinstance(data, dict):
        raise ValueError("Settings must be a JSON object.")
    current = read_config()
    base = defaults()
    look = {key: copy.deepcopy(current.get(key, value)) for key, value in base.items()}
    look.update({key: value for key, value in data.items() if key in base})
    look['power_auto_low_battery']=look['power_auto_low_battery'] is True
    look['power_reduce_on_battery']=look['power_reduce_on_battery'] is True
    look['bar_clock_centered']=look['bar_clock_centered'] is True
    for key in ('bar_autohide','launcher_link_geometry','launcher_icons','launcher_counter','launcher_custom_size','launcher_show_recent_files','launcher_prewarm','launcher_command_confirm','launcher_show_hints'):
        if type(look[key]) is not bool:look[key]=base[key]
    providers = copy.deepcopy(base['launcher_providers'])
    if isinstance(look.get('launcher_providers'), dict):
        for key, value in look['launcher_providers'].items():
            if key in providers: providers[key] = value is not False
    look['launcher_providers'] = providers
    for key in ('launcher_hidden_apps','launcher_pinned_apps'):
        values = look.get(key)
        look[key] = list(dict.fromkeys(v for v in values if isinstance(v, str)))[:500] if isinstance(values, list) else []
    if 'nightlight_mode' not in current and 'nightlight_mode' not in data:
        look['nightlight_mode'] = 'on' if look.get('nightlight_enabled') is True else 'off'
    if look.get('launcher_backend') not in ('native','fuzzel'): look['launcher_backend']='native'
    if look.get('launcher_scope') not in ('all','apps'): look['launcher_scope']='all'
    if not isinstance(look.get('launcher_web_engine'), str): look['launcher_web_engine']='ddg'
    look['launcher_web_engine'] = look['launcher_web_engine'][:32]
    for key, low, high in (('launcher_max_results',4,30),('launcher_max_files',8,60),('launcher_history_limit',10,500)):
        look[key] = round(clamp(look[key],low,high,base[key]))
    look['launcher_opacity'] = round(clamp(look['launcher_opacity'],0.55,1,base['launcher_opacity']),2)
    for key,low,high in [('bar_hide_delay',250,2000),('launcher_width',20,90),('launcher_rows',4,20),('wallpaper_thumbnail_size',140,280)]:
        look[key]=round(clamp(look[key],low,high,base[key]))
    for key,values in {'launcher_match':('fzf','fuzzy','exact'),'wallpaper_sort':('name','newest','recent'),'wallpaper_apply_mode':('instant','browse'),'wallpaper_fit':('crop','fit')}.items():
        if look[key] not in values:look[key]=base[key]
    look['bar_island_mode']='modules' if look['bar_island_mode']=='modules' else 'groups'
    look['workspace_names']={str(k):str(v)[:40] for k,v in look['workspace_names'].items() if str(k).isdigit()} if isinstance(look['workspace_names'],dict) else {}
    look['recent_colours']=[v for v in look['recent_colours'] if isinstance(v,str) and re.fullmatch(r'#[0-9a-fA-F]{6}',v)][:12] if isinstance(look['recent_colours'],list) else []
    for key, high in (("gaps_in", 80), ("gaps_out", 120), ("border_size", 12), ("rounding", 32), ("ui_radius", 32)):
        look[key] = round(clamp(look[key], 0, high, base[key]))
    for key in ("opacity", "inactive_opacity"):
        look[key] = round(clamp(look[key], 0.55, 1, base[key]), 2)
    for key in ("nightlight_enabled", "link_rounding", "bar_link_windows", "bar_all_monitors", "bar_hide_fullscreen", "audio_auto_headphones", "blur", "bar_visible", "bar_title", "shadows", "desktop_visible", "desktop_grid", "animations_enabled", "animate_windows", "animate_workspaces", "animate_layers", "animate_fade", "animate_ui", "fetch_enabled", "fetch_compact", "theme_auto", "theme_bar_override", "theme_font_override", "agent_show_local_models", "display_auto_profiles", "edge_drawers", "glass_blur", "edge_drawer_handles", "edge_drawer_settings", "edge_drawer_media", "edge_drawer_power"):
        if type(look[key]) is not bool:
            look[key] = base[key]
    look["bar_density"] = "compact" if look["bar_density"] == "compact" else "comfortable"
    modules = look["bar_modules"]
    look["bar_modules"] = list(dict.fromkeys(m for m in modules if isinstance(m, str) and m in MODULES)) if isinstance(modules, list) else MODULES[:]
    ranges = {"bar_height": (30,64), "bar_radius": (0,30), "bar_margin_x": (0,48), "bar_margin_y": (0,32), "bar_font_size": (10,18), "ui_font_size": (8,18), "bar_icon_size": (14,26), "bar_spacing": (0,12), "monitor_interval": (2,15), "desktop_grid_size": (20,120), "animation_duration": (60,500), "dropdown_width": (40,100), "dropdown_height": (25,90), "lock_minutes": (1,120), "dpms_minutes": (0,120), "suspend_minutes": (0,240), "blur_size": (1,10), "blur_passes": (1,4), "agent_refresh_minutes": (5,60), "nightlight_temperature": (1000,6500)}
    for key, (low, high) in ranges.items():
        look[key] = round(clamp(look[key], low, high, base[key]))
    for key, low, high in [('bar_padding',2,16),('bar_group_gap',4,40),('bar_border',0,4),('bar_window_gap',0,32),('wallpaper_duration',450,1000)]:
        look[key]=round(clamp(look[key],low,high,base[key]))
    for key in ('wallpaper_favourites','wallpaper_recent'):
        look[key]=list(dict.fromkeys(p for p in look[key] if isinstance(p,str)))[:200] if isinstance(look[key],list) else []
    look['theme_source']=round(clamp(look['theme_source'],0,4,0))
    for key,options in {'theme_mode':('auto','dark','light'),'nightlight_mode':('off','on','auto'),'theme_variant':('tonal','vibrant','expressive','muted'),'launcher_style':('desktop','compact','comfortable','spotlight','minimal','wide'),'launcher_theme':('wallpaper','glass','contrast','light','monochrome'),'launcher_position':('auto','center','top'),'launcher_font':('mono','interface'),'calendar_style':('month','compact','week'),'calendar_theme':('filled','outline','soft'),'calendar_week_start':('monday','sunday'),'bar_hover_style':('none','soft','accent','pill','underline','dot','glow')}.items():
        if look[key] not in options:look[key]=base[key]
    for key in ('ui_font_family','mono_font_family'):
        if not isinstance(look[key],str) or not re.fullmatch(r'[\w .+\-]{1,100}',look[key]):look[key]=base[key]
    for key in ("bar_opacity", "dropdown_opacity"):
        look[key] = round(clamp(look[key], 0.5, 1, base[key]), 2)
    look["panel_opacity"] = round(clamp(look["panel_opacity"], 0.35, 0.95, base["panel_opacity"]), 2)
    look["edge_drawer_delay"] = round(clamp(look["edge_drawer_delay"], 80, 600, base["edge_drawer_delay"]))
    look["edge_drawer_motion"] = round(clamp(look["edge_drawer_motion"], 0.6, 1.5, base["edge_drawer_motion"]), 2)
    look["edge_drawer_width"] = round(clamp(look["edge_drawer_width"], 320, 480, base["edge_drawer_width"]))
    look["edge_drawer_media_height"] = round(clamp(look["edge_drawer_media_height"], 260, 360, base["edge_drawer_media_height"]))
    for key, options in {"bar_style": ("floating","solid","islands"), "bar_position": ("top","bottom"), "animation_curve": ("quick","smooth","linear"), "window_animation": ("popin","slide","fade"), "workspace_animation": ("slide","slidefade","fade"), "dropdown_edge": ("top","bottom")}.items():
        if look[key] not in options: look[key] = base[key]
    for key in ("bar_background", "bar_accent"):
        if not isinstance(look[key], str) or not re.fullmatch(r'#[0-9a-fA-F]{6}', look[key]): look[key] = base[key]
    if look.get('lock_style') not in ('quiet-glass','minimal'):look['lock_style']=base['lock_style']
    if look.get('agent_default') not in ('opencode',):look['agent_default']=base['agent_default']
    if not isinstance(look.get('agent_workdir'),str) or not look['agent_workdir'].strip():look['agent_workdir']=base['agent_workdir']
    look['agent_workdir']=look['agent_workdir'][:500]
    if not isinstance(look.get('agent_local_model'),str):look['agent_local_model']=base['agent_local_model']
    # Migrate only real pre-layout configs (or an explicit legacy import).
    # A fresh profile keeps the modern default layout instead of being reduced
    # to the old bar_modules list.
    if "bar_layout" not in current and "bar_layout" not in data and (current or "bar_modules" in data):
        look["bar_layout"] = copy.deepcopy(base["bar_layout"])
        look["bar_layout"]["right"] = look["bar_modules"][:]
        position = look["bar_layout"]["right"].index("power") if "power" in look["bar_layout"]["right"] else len(look["bar_layout"]["right"])
        look["bar_layout"]["right"][position:position] = ["terminal", "help"]
        if not look["bar_title"]: look["bar_layout"]["left"] = ["workspaces"]
    layout, seen = {}, set()
    for zone in ("left", "center", "right"):
        items = look["bar_layout"].get(zone, []) if isinstance(look["bar_layout"], dict) else base["bar_layout"][zone]
        layout[zone] = []
        for item in items if isinstance(items, list) else []:
            if isinstance(item, str) and item in BAR_TYPES and item not in seen:
                layout[zone].append(item); seen.add(item)
    look["bar_layout"] = layout
    options = module_defaults()
    supplied = look["bar_widget_settings"] if isinstance(look["bar_widget_settings"], dict) else {}
    for name, values in supplied.items():
        if name not in BAR_TYPES or not isinstance(values, dict): continue
        options.setdefault(name, {})
        for key, value in values.items():
            if key in ("format24", "showDate", "seconds", "percentage", "remaining", "name", "count", "artist", "relevant", "labels", "showTemperature", "weekNumbers", "groupWorkspaces", "includeSpecial", "showApp", "showWorkspace", "showClose", "showActive") and type(value) is bool: options[name][key] = value
            elif key == "sortMode": options[name][key] = value if value in ("workspace", "recent", "app", "title") else "workspace"
            elif key == "scope": options[name][key] = value if value in ("all", "current") else "all"
            elif key == 'maxWidth': options[name][key]=round(clamp(value,40,400,160))
            elif key == 'priority': options[name][key]=round(clamp(value,0,100,50))
            elif key == 'titleMode': options[name][key]=value if value in ('app','title','both') else 'title'
            elif key == 'display':
                allowed={'audio':('icon','percentage'),'battery':('icon','percentage','time','both'),'network':('icon','name'),'bluetooth':('icon','count'),'notifications':('icon','count'),'media':('icon','title','artist'),'system':('icon','cpu','memory','both'),'weather':('icon','both'),'agent':('icon','cost')}
                if value in allowed.get(name,()):options[name][key]=value
            elif key == 'visibility':options[name][key]=value if value in ('auto','keep','overflow','active') else 'auto'
            elif key == 'clickAction':options[name][key]=value if value in ('default','controls','settings') else 'default'
            elif key == 'cycle' and name == 'clock': options[name][key]=[v for v in value if v in ('24','12','date','stacked','analog')] if isinstance(value,list) else ['24','12','date','stacked','analog']
            elif key == "zone": options[name][key] = "utc" if value == "utc" else "local"
            elif key == "metric": options[name][key] = value if value in ("cpu","memory","both") else "both"
            elif key == "unit" and name == "weather": options[name][key] = value if value in ("", "metric", "imperial") else ""
            elif key == "location" and name == "weather": options[name][key] = str(value).replace("\n", " ").strip()[:120]
            elif key == "refreshMinutes" and name == "weather": options[name][key] = round(clamp(value, 5, 60, 15))
            elif key in ("base", "step"): options[name][key] = round(clamp(value,1,10,4 if key=="base" else 5))
            elif key=='style' and name=='workspaces':options[name][key]=value if value in ('minimal','numbers','dots','pills','underline','dashes','greek','kanji','omarchy','inverted','accent','outline','bracket','grow','carousel') else 'minimal'
            elif key=='style' and name=='clock':options[name][key]=value if value in ('digital','stacked','analog') else 'digital'
    look["bar_widget_settings"] = options
    widgets, ids = [], set()
    for widget in look["desktop_widgets"][:24] if isinstance(look["desktop_widgets"], list) else []:
        if not isinstance(widget, dict) or widget.get("type") not in DESKTOP_TYPES: continue
        identifier = str(widget.get("id", ""))
        if not re.fullmatch(r'[a-zA-Z0-9_-]{1,80}', identifier) or identifier in ids: continue
        ids.add(identifier)
        values = widget.get("settings", {})
        if not isinstance(values, dict): values = {}
        settings = {"background": "transparent" if values.get("background") == "transparent" else "card", "opacity": round(clamp(values.get("opacity",.9),0.2,1,.9),2), "autoStrength": round(clamp(values.get("autoStrength",.8),0,1,.8),2), "fontScale": round(clamp(values.get("fontScale",1),.7,1.8,1),2), "text": str(values.get("text","Your note"))[:4000].replace('\x00',''), "zone": "utc" if values.get("zone") == "utc" else "local"}
        for key, default in (("format24",True),("showDate",True),("seconds",False),("showStorage",True),("showTemperature",True),("autoStyle",False)):
            settings[key] = values.get(key) if type(values.get(key)) is bool else default
        settings['style']=values.get('style') if values.get('style') in ('digital','stacked','analog') else 'digital'
        settings['calendarStyle']=values.get('calendarStyle') if values.get('calendarStyle') in ('inherit','month','compact','week') else 'inherit'
        if widget['type'] == 'ryoku':
            # Keep unavailable widget IDs so temporarily missing runtimes do not
            # erase a saved layout. Only catalogue entries may be instantiated.
            identifier_value = str(values.get('ryokuId', ''))
            if not re.fullmatch(r'[a-zA-Z0-9_-]{1,120}', identifier_value):
                continue
            settings['ryokuId'] = identifier_value
        monitor = str(widget.get("monitor", ""))
        if monitor != "*" and not re.fullmatch(r'[A-Za-z0-9._:-]{1,64}', monitor):
            monitor = ""
        widgets.append({"id":identifier, "type":widget["type"], "monitor":monitor, "x":round(clamp(widget.get("x"),0,1,.06),4), "y":round(clamp(widget.get("y"),0,1,.08),4), "width":round(clamp(widget.get("width"),160,800,280)), "height":round(clamp(widget.get("height"),100,600,160)), "settings":settings})
    look["desktop_widgets"] = widgets
    outputs = {}
    supplied_outputs = look.get("wallpaper_outputs")
    if isinstance(supplied_outputs, dict):
        for name, value in supplied_outputs.items():
            if not isinstance(name, str) or not re.fullmatch(r'[A-Za-z0-9._:-]{1,64}', name):
                continue
            if not isinstance(value, str):
                continue
            path = Path(value).expanduser()
            if path.is_file() and path.suffix.lower() in IMAGE_SUFFIXES:
                outputs[name] = str(path.resolve())
    look["wallpaper_outputs"] = outputs
    if look["wallpaper"]:
        wall = Path(str(look["wallpaper"])).expanduser()
        if not wall.is_file() or wall.suffix.lower() not in IMAGE_SUFFIXES:
            raise ValueError("The selected wallpaper is missing or is not a supported image.")
        look["wallpaper"] = str(wall.resolve())
    else:
        look["wallpaper"] = ""
    return look



def js_defaults():
    """Return the pristine defaults as the JS object literal used by Schema.js."""
    return json.dumps(defaults(), ensure_ascii=False)


def atomic_write(path, text):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix=path.name + ".", suffix=".tmp")
    try:
        with os.fdopen(fd, "w") as handle:
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
