"""Wallpaper palette distribution and conservative live reloads."""
import ast
import configparser
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import time
from rice_launcher import render_launcher
from rice_lock_theme import prepare_background, relevant as lock_relevant
from rice_palette import atomic, extract, rgb
from rice_theme_formats import render
try:
    from rice_terminal_palette import selected as terminal_selected, files as terminal_files
except Exception:
    terminal_selected = lambda: None
    terminal_files = lambda palette: {}


def command(args, timeout=8):
    try:
        value=subprocess.run(list(map(str,args)),capture_output=True,text=True,timeout=timeout)
        return value.returncode==0,value.stdout.strip(),value.stderr.strip()
    except (OSError,subprocess.TimeoutExpired) as error:
        return False,'',str(error)


def accepts_reload_signal(pid, sig):
    """Kitty renderers handle SIGUSR1 via signalfd; waiting clients do not."""
    try:
        fields=dict(line.split(':',1) for line in (Path('/proc')/str(pid)/'status').read_text().splitlines() if ':' in line)
        handled=int(fields.get('SigBlk','0').strip(),16)|int(fields.get('SigCgt','0').strip(),16)
        return bool(handled & (1 << (int(sig)-1)))
    except (OSError,ValueError):
        return False


def ini(text, section, updates):
    pattern=re.compile(r'(?ms)^\['+re.escape(section)+r'\]\s*\n(.*?)(?=^\[|\Z)')
    match=pattern.search(text)
    body=match.group(1) if match else ''
    for key,value in updates.items():
        expression=re.compile(r'(?m)^\s*'+re.escape(key)+r'\s*=.*$')
        line=key+'='+str(value)
        body=expression.sub(lambda _:line,body) if expression.search(body) else body.rstrip()+'\n'+line+'\n'
    replacement='['+section+']\n'+body.strip()+'\n\n'
    return text[:match.start()]+replacement+text[match.end():] if match else text.rstrip()+'\n\n'+replacement


def points(value):
    """Shell sizes are CSS pixels; GTK, Qt and terminals take points (4/3 px at 96 dpi)."""
    return str(round(float(value) * 0.75, 1))


def block(text, name, content, comment='#'):
    opening=comment+' BEGIN '+name+(' */' if comment=='/*' else '')
    closing=comment+' END '+name+(' */' if comment=='/*' else '')
    expression=re.compile(re.escape(opening)+r'.*?'+re.escape(closing)+r'\n?',re.S)
    value=opening+'\n'+content.rstrip()+'\n'+closing+'\n'
    return expression.sub(lambda _:value,text) if expression.search(text) else text.rstrip()+'\n\n'+value


class ThemeEngine:
    def __init__(self, home=None, config=None, templates=None, journal=None, settings_journal=None):
        self.home=Path(home or Path.home())
        self.config=Path(config or os.environ.get('XDG_CONFIG_HOME',self.home/'.config'))
        self.data=Path(os.environ.get('XDG_DATA_HOME',self.home/'.local/share'))
        self.cache=Path(os.environ.get('XDG_CACHE_HOME',self.home/'.cache'))/'rice/palettes'
        self.root=self.config/'rice/theme'
        self.look=self.config/'rice/look.json'
        self.templates=Path(templates or os.environ.get('RICE_THEME_TEMPLATES',self.data/'rice/theme-templates'))
        self.journal=journal
        self.settings_journal=settings_journal
        self.pending=[]
        self.preview=os.environ.get('RICE_STAGE_PREVIEW')=='1' or os.environ.get('RICE_THEME_TEST')=='1'
    def preferences(self):
        return json.loads(self.look.read_text()) if self.look.exists() else {}
    def write(self,path,text):
        path=Path(path)
        if self.journal:self.journal(path)
        mode=path.stat().st_mode&0o777 if path.exists() and not path.is_symlink() else 0o644
        return atomic(path,text,mode)
    def ryoku_colors_path(self):
        cache=Path(os.environ.get('XDG_CACHE_HOME',self.home/'.cache'))
        return cache/'ryoku/colors.json'
    def current_wallpaper(self):
        if not self.preview or os.environ.get('RICE_THEME_QUERY')=='1':
            ok,out,_=command(['awww','query'])
            if ok:
                for value in re.findall(r'currently displaying: image: (.+)',out):
                    path=Path(value.strip()).expanduser()
                    if path.is_file():return path.resolve()
        value=self.preferences().get('wallpaper')
        if value and Path(value).is_file():return Path(value).resolve()
        raise RuntimeError('No current wallpaper image could be found.')
    def firefox_profiles(self):
        found=[]
        for folder in (self.config/'mozilla/firefox',self.home/'.mozilla/firefox',self.home/'snap/firefox/common/.mozilla/firefox'):
            filename=folder/'profiles.ini'
            if not filename.exists():continue
            parser=configparser.RawConfigParser();parser.read(filename)
            for section in parser.sections():
                if not section.startswith('Profile') or not parser.has_option(section,'Path'):continue
                path=Path(parser.get(section,'Path'))
                if parser.get(section,'IsRelative',fallback='1')=='1':path=folder/path
                path=path.resolve()
                if path.is_dir() and path.is_relative_to(self.home) and path not in found:found.append(path)
        return found
    def managed_files(self,palette,prefs):
        prepare_background(palette,prefs,self.root)
        rendered=render(palette,prefs,self.templates,lock_root=self.root)
        fixed = terminal_selected()
        if fixed:
            rendered.update(terminal_files(fixed))
        files={self.root/name:text for name,text in rendered.items()}
        # Install the generated colorschemes where Vim and Neovim can select them
        # by name; the shim below keeps the complementary one live.
        vim_colors={'rice-complement.vim':rendered['vim-complement.vim'],
                    'rice-wallpaper.vim':rendered['vim-wallpaper.vim']}
        targets=[self.home/'.vim/colors']
        if (self.config/'nvim').is_dir():targets.append(self.config/'nvim/colors')
        for folder in targets:
            for name,text in vim_colors.items():files[folder/name]=text
        roles=palette['roles']
        ansi=palette.get('ansi') or []
        def ink(index,fallback): return ansi[index] if index<len(ansi) else roles[fallback]
        ryoku={
            'background':roles['bg'],'foreground':roles['text'],'cursor':roles['accent'],
            'surface':roles['surface'],'surfaceContainer':roles['surface'],
            'surfaceContainerHigh':roles['surfaceHi'],'surfaceContainerHighest':roles['hover'],
            'surfaceContainerLow':roles['panel'],'surfaceContainerLowest':roles['bg'],
            'surfaceVariant':roles['surfaceHi'],'outline':roles['border'],'outlineVariant':roles['border'],
            'onSurface':roles['text'],'onSurfaceVariant':roles['subtext'],
            'primary':roles['accent'],'onPrimary':roles['onAccent'],'primaryContainer':roles['selected'],'onPrimaryContainer':roles['text'],
            'secondary':roles['secondary'],'onSecondary':roles['bg'],'secondaryContainer':roles['surfaceHi'],'onSecondaryContainer':roles['text'],
            'tertiary':roles['tertiary'],'onTertiary':roles['bg'],'tertiaryContainer':roles['selected'],'onTertiaryContainer':roles['text'],
            'error':roles['red'],'onError':roles['bg'],'errorContainer':roles['surfaceHi'],'onErrorContainer':roles['text'],
            'surfaceTint':roles['accent'],'inverseSurface':roles['text'],'inverseOnSurface':roles['bg'],
            'scrim':'#000000','shadow':'#000000'
        }
        for index in range(16):
            ryoku['color'+str(index)]=ink(index,('bg','red','green','yellow','accent','tertiary','secondary','text')[index % 8])
        files[self.ryoku_colors_path()]=json.dumps(ryoku,indent=2)+'\n'
        for version in ('qt5ct','qt6ct'):
            files[self.config/version/'colors/RiceWallpaper.conf']=rendered[version+'.conf']
            path=self.config/version/(version+'.conf')
            if prefs.get('theme_font_override') and path.exists():
                weight=400 if version=='qt6ct' else 50
                files[path]=ini(path.read_text(),'Fonts',{'general':'"'+prefs.get('ui_font_family','Noto Sans')+','+points(prefs.get('ui_font_size',11))+',-1,5,'+str(weight)+',0,0,0,0,0"'})
        for suffix in ('kvconfig','svg'):
            files[self.config/('Kvantum/RiceWallpaper/RiceWallpaper.'+suffix)]=rendered['RiceWallpaper.'+suffix]
        for slot in ('a','b'):
            files[self.data/f'org.gnome.Ptyxis/palettes/rice-wallpaper-{slot}.palette']=rendered['ptyxis.palette']
        if (self.config/'opencode').is_dir():files[self.config/'opencode/themes/rice-wallpaper.json']=rendered['opencode.json']
        for profile in self.firefox_profiles():
            path=profile/'chrome/userChrome.css'
            previous=path.read_text() if path.exists() else ''
            files[path]=block(previous,'RICE WALLPAPER',rendered['firefox.css'],'/*')
        # Chromium's documented Linux SystemTheme enum: GTK=1, Qt=2.
        chrome_running=not self.preview and command(['pgrep','-u',str(os.getuid()),'-x','chrome'])[0]
        for path in (self.config/'google-chrome').glob('*/Preferences'):
            if path.parent.name!='Default' and not path.parent.name.startswith('Profile '):continue
            try:data=json.loads(path.read_text())
            except (OSError,ValueError):continue
            theme=data.get('extensions',{}).get('theme',{})
            if chrome_running:
                if theme.get('system_theme')!=1 or theme.get('id','')!='':self.pending.append('Chrome GTK selection: close Chrome to apply')
                continue
            data.setdefault('extensions',{}).setdefault('theme',{}).update({'system_theme':1,'id':''})
            data['extensions']['theme'].pop('pack',None)
            browser=data.get('browser',{}).get('theme',{})
            for key in ('user_color2','color_variant2','is_grayscale2'):browser.pop(key,None)
            files[path]=json.dumps(data,separators=(',',':'))
        godot_files=list((self.config/'godot').glob('editor_settings-*.tres'))
        godot_running=not self.preview and bool(godot_files) and command(['pgrep','-u',str(os.getuid()),'-x','godot|godot4'])[0]
        if godot_running:self.pending.append('Godot editor colours: close the editor to apply')
        else:
            colors=palette['roles']
            godot={'interface/theme/base_color':'panel','interface/theme/accent_color':'accent',
                'symbol_color':'secondary','keyword_color':'tertiary','control_flow_keyword_color':'tertiary',
                'base_type_color':'secondary','engine_type_color':'secondary','user_type_color':'secondary',
                'comment_color':'faint','doc_comment_color':'subtext','string_color':'green',
                'background_color':'bg','completion_background_color':'surface','completion_selected_color':'selected',
                'completion_existing_color':'hover','completion_font_color':'text','text_color':'text',
                'line_number_color':'faint','safe_line_number_color':'green','caret_color':'text','selection_color':'selected',
                'brace_mismatch_color':'red','current_line_color':'surface','line_length_guideline_color':'border',
                'word_highlighted_color':'hover','number_color':'yellow','function_color':'accent','member_variable_color':'secondary',
                'mark_color':'red','warning_color':'yellow','breakpoint_color':'red','code_folding_color':'faint','search_result_color':'selected'}
            for path in godot_files:
                text=path.read_text()
                for key,role in godot.items():
                    name=key if '/' in key else 'text_editor/theme/highlighting/'+key
                    value='Color('+', '.join(f'{channel/255:.6f}' for channel in rgb(colors[role]))+', 1)'
                    text=re.sub(r'(?m)^'+re.escape(name)+r'\s*=.*$',name+' = '+value,text)
                if 'interface/theme/preset =' not in text:text+='\ninterface/theme/preset = "Custom"\n'
                else:text=re.sub(r'(?m)^interface/theme/preset\s*=.*$','interface/theme/preset = "Custom"',text)
                files[path]=text
        # Keep the launcher's non-theme settings intact.
        fuzzel=self.config/'fuzzel/fuzzel.ini'
        if fuzzel.exists():
            files[fuzzel]=render_launcher(fuzzel.read_text(),palette,prefs)
        return files
    def install_adapters(self, palette=None):
        def edit(relative,callback):
            path=self.config/relative
            if path.exists():self.write(path,callback(path.read_text()))
        # User CSS stays available as a base; the generated colour-only sheet is last.
        for version,name in [('gtk-3.0','gtk3'),('gtk-4.0','gtk4')]:
            path=self.config/version/'gtk.css';base=path.with_name('gtk-rice-base.css')
            if not base.exists() and path.exists():self.write(base,path.read_text())
            prefix='@import url("gtk-rice-base.css");\n' if base.exists() else ''
            self.write(path,prefix+'@import url('+json.dumps((self.root/(name+'.css')).as_uri())+');\n')
        for slot in ('A','B'):
            folder=self.home/('.themes/RiceWallpaper'+slot)
            self.write(folder/'index.theme','[Desktop Entry]\nName=Rice Wallpaper\nType=X-GNOME-Metatheme\n[X-GNOME-Metatheme]\nGtkTheme=RiceWallpaper'+slot+'\n')
            base='gtk-contained.css' if palette and palette.get('mode')=='light' else 'gtk-contained-dark.css'
            self.write(folder/'gtk-3.0/gtk.css','@import url("resource:///org/gtk/libgtk/theme/Adwaita/'+base+'");\n@import url('+json.dumps((self.root/'gtk3.css').as_uri())+');\n')
        for version in ('qt5ct','qt6ct'):
            edit(version+'/'+version+'.conf',lambda text,v=version:ini(text,'Appearance',{'color_scheme_path':self.config/v/'colors/RiceWallpaper.conf','custom_palette':'true'}))
        path=self.config/'Kvantum/kvantum.kvconfig'
        self.write(path,ini(path.read_text() if path.exists() else '', 'General',{'theme':'RiceWallpaper'}))
        edit('kitty/kitty.conf',lambda text: re.sub(r'(?m)^include\s+.*(?:omarchy/current/theme/kitty\.conf|rice/theme/kitty\.conf)\s*$', 'include '+str(self.root/'kitty.conf'),text) if re.search(r'(?m)^include\s+.*(?:omarchy/current/theme/kitty\.conf|rice/theme/kitty\.conf)',text) else text.rstrip()+'\ninclude '+str(self.root/'kitty.conf')+'\n')
        edit('foot/foot.ini',lambda text:ini(text,'main',{'include':self.root/'foot.ini'}))
        edit('ghostty/config',lambda text:block(text,'RICE COLOURS','config-file = '+str(self.root/'ghostty.conf')))
        edit('alacritty/alacritty.toml',lambda text: re.sub(r'~?/home/tom/\.local/state/omarchy/current/theme/alacritty\.toml|~/\.local/state/omarchy/current/theme/alacritty\.toml',str(self.root/'alacritty.toml'),text))
        def wezterm(text):
            if '-- BEGIN RICE COLOURS' in text:return text
            code='local rice_theme = '+json.dumps(str(self.root/'wezterm.lua'))+'\nlocal ok, colors = pcall(dofile, rice_theme)\nif ok then config.colors = colors end\nwezterm.add_to_config_reload_watch_list(rice_theme)\n'
            return text.replace('return config','-- BEGIN RICE COLOURS\n'+code+'-- END RICE COLOURS\nreturn config')
        edit('wezterm/wezterm.lua',wezterm)
        edit('btop/btop.conf',lambda text:re.sub(r'(?m)^color_theme\s*=.*$','color_theme = '+json.dumps(str(self.root/'btop.theme')),text))
        yazi=self.config/'yazi/theme.toml'
        if yazi.exists():
            base=yazi.with_name('theme.before-rice.toml')
            if not base.exists():self.write(base,yazi.read_text())
            # This installation used only a flavor selector. Explicit colours take precedence.
            self.write(yazi,'# Generated by rice-theme; previous theme saved beside this file.\n'+(self.root/'yazi.toml').read_text())
        sway=self.config/'swaync/style.css';base=sway.with_name('style.before-rice.css')
        if sway.exists() and not base.exists():self.write(base,sway.read_text())
        if base.exists():self.write(sway,'@import url("style.before-rice.css");\n@import url('+json.dumps((self.root/'swaync.css').as_uri())+');\n')
        self.write(self.config/'palette/current/tmux.conf','source-file '+json.dumps(str(self.root/'tmux.conf'))+'\n')
        self.write(self.config/'palette/current/shell.sh','. '+json.dumps(str(self.root/'shell.sh'))+'\n')
        vim='''" Wallpaper theme, refreshed when returning to Vim.
function! RiceThemeRefresh() abort
  let l:name = get(g:, 'colors_name', 'rice-complement')
  let l:file = l:name ==# 'rice-wallpaper' ? 'vim-wallpaper.vim' : 'vim.vim'
  let l:path = expand('~/.config/rice/theme/' . l:file)
  if !filereadable(l:path) | return | endif
  let l:stamp = get(readfile(l:path, '', 1), 0, '')
  if get(g:, 'rice_theme_stamp', '') !=# l:stamp
    execute 'source ' . fnameescape(l:path)
    let g:rice_theme_stamp = l:stamp
  endif
endfunction
call RiceThemeRefresh()
augroup RiceWallpaperTheme
  autocmd!
  autocmd FocusGained * call RiceThemeRefresh()
augroup END
'''
        self.write(self.config/'palette/current/vim.vim',vim)
        for profile in self.firefox_profiles():
            path=profile/'user.js';text=path.read_text() if path.exists() else ''
            self.write(path,block(text,'RICE WALLPAPER','user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);','//'))
        tui=self.config/'opencode/tui.json'
        if tui.exists():
            value=json.loads(tui.read_text());value['theme']='rice-wallpaper';self.write(tui,json.dumps(value,indent=2)+'\n')
        environment=self.config/'environment.d/90-rice-theme.conf'
        self.write(environment,'QT_QPA_PLATFORMTHEME=qt6ct\nQT_STYLE_OVERRIDE=kvantum\n')
    def reload(self, palette, prefs):
        results={}
        def invoke(name,args):
            if self.settings_journal and len(args)>3 and args[:2]==['gsettings','set']:self.settings_journal(args[2],args[3])
            ok,out,error=command(args);results[name]={'ok':ok,'detail':error[:200] if not ok else ''};return out if ok else ''
        old=command(['gsettings','get','org.gnome.desktop.interface','gtk-theme'])[1]
        slot='B' if 'RiceWallpaperA' in old else 'A'
        theme='RiceWallpaper'+slot
        light=palette.get('mode')=='light'
        for version in ('gtk-3.0','gtk-4.0'):
            path=self.config/version/'settings.ini';text=path.read_text() if path.exists() else ''
            values={'gtk-theme-name':theme,'gtk-application-prefer-dark-theme':0 if light else 1}
            if prefs.get('theme_font_override'):values['gtk-font-name']=prefs.get('ui_font_family','Noto Sans')+' '+points(prefs.get('ui_font_size',11))
            self.write(path,ini(text,'Settings',values))
        invoke('gtk-theme',['gsettings','set','org.gnome.desktop.interface','gtk-theme',theme])
        invoke('gtk-scheme',['gsettings','set','org.gnome.desktop.interface','color-scheme','prefer-light' if light else 'prefer-dark'])
        if prefs.get('theme_font_override'):invoke('gtk-font',['gsettings','set','org.gnome.desktop.interface','font-name',prefs.get('ui_font_family','Noto Sans')+' '+points(prefs.get('ui_font_size',11))])
        invoke('qt-environment',['systemctl','--user','set-environment','QT_QPA_PLATFORMTHEME=qt6ct','QT_STYLE_OVERRIDE=kvantum'])
        invoke('hyprland',['hyprctl','eval','do\n'+(self.root/'hyprland.lua').read_text()+'\nend'])
        invoke('swaync',['swaync-client','-rs'])
        invoke('tmux',['tmux','source-file',self.root/'tmux.conf'])
        for executable,sig in [('kitty',signal.SIGUSR1),('ghostty',signal.SIGUSR2)]:
            ok,pids,_=command(['pgrep','-u',str(os.getuid()),'-x',executable])
            count=0
            if ok:
                for pid in pids.split():
                    if executable=='kitty' and not accepts_reload_signal(pid,sig):continue
                    try:os.kill(int(pid),sig);count+=1
                    except ProcessLookupError:pass
            results[executable]={'ok':True,'reloaded':count}
        # Terminal profile colours only; fonts, opacity and profile identities are retained.
        uuid=command(['gsettings','get','org.gnome.Ptyxis','default-profile-uuid'])[1].strip("'\"")
        if uuid:
            invoke('ptyxis',['gsettings','set','org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/'+uuid+'/','palette','rice-wallpaper-'+slot.lower()])
        raw=command(['gsettings','get','org.gnome.Terminal.ProfilesList','list'])[1]
        try:uuids=ast.literal_eval(raw)
        except (ValueError,SyntaxError):uuids=[]
        for uuid in uuids:
            path='org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:'+uuid+'/'
            for key,value in [('use-theme-colors','false'),('background-color',palette['roles']['bg']),('foreground-color',palette['roles']['text']),('palette',repr(palette['ansi']))]:
                invoke('gnome-terminal-'+key,['gsettings','set',path,key,value])
        return results
    def apply(self,wallpaper=None,force=False,reload=True,sync_look=False,install=False):
        self.root.mkdir(parents=True,exist_ok=True)
        with (self.root/'apply.lock').open('w') as lock:
            fcntl.flock(lock,fcntl.LOCK_EX)
            if reload and not self.preview:
                ok,out,_=command([self.home/'.local/bin/rice-lock','status'])
                if not ok or json.loads(out).get('secure',True):
                    return {'ok':True,'deferred':True,'message':'Colour reload deferred until normal unlock.'}
            prefs=self.preferences()
            self.pending=[]
            path=Path(wallpaper).resolve() if wallpaper else self.current_wallpaper()
            existing=self.root/'palette.json'
            if prefs.get('theme_auto',True) or not existing.exists():palette=extract(path,prefs,self.cache)
            else:palette=json.loads(existing.read_text())
            if wallpaper is None and self.current_wallpaper()!=path:return {'ok':True,'stale':True,'message':'A newer wallpaper is being applied.'}
            relevant={key:value for key,value in prefs.items() if key in ('theme_auto','ui_font_family','ui_font_size','mono_font_family','theme_font_override','rounding','link_rounding','ui_radius') or key.startswith('launcher_')}
            if prefs.get('launcher_link_geometry',True):relevant.update({key:prefs.get(key) for key in ('rounding','border_size')})
            if prefs.get('launcher_style')=='desktop':relevant['bar_height']=prefs.get('bar_height')
            relevant['lockscreen']=lock_relevant(prefs,path)
            signature=hashlib.sha256(json.dumps([2,palette['key'],relevant],sort_keys=True).encode()).hexdigest()
            status_file=self.root/'status.json'
            try:previous=json.loads(status_file.read_text())
            except (OSError,ValueError):previous={}
            if not force and not install and not previous.get('pendingApps') and previous.get('signature')==signature and self.ryoku_colors_path().exists() and (self.home/'.vim/colors/rice-complement.vim').exists() and all((self.root/name).exists() for name in ('palette.json','gtk3.css','gtk4.css','kitty.conf','hyprland.lua','hyprlock.conf','lockscreen-background.png','lockscreen-state.json')):
                if sync_look and prefs.get('wallpaper')!=str(path):
                    latest=self.preferences();latest['wallpaper']=str(path);self.write(self.look,json.dumps(latest,indent=2)+'\n')
                return {**previous,'changedFiles':0,'cached':True}
            files=self.managed_files(palette,{**prefs,'wallpaper':str(path)})
            changed=[]
            # Commit the watched palette last, after its application assets are ready.
            entry=files.pop(self.root/'palette.json')
            for filename,text in files.items():
                if self.write(filename,text):changed.append(str(filename))
            if (self.config/'yazi/theme.toml').exists() and (self.config/'yazi/theme.before-rice.toml').exists():self.write(self.config/'yazi/theme.toml',files[self.root/'yazi.toml'])
            self.write(self.root/'palette.json',entry)
            if install:self.install_adapters(palette)
            if sync_look and prefs.get('wallpaper')!=str(path):
                latest=self.preferences();latest['wallpaper']=str(path);self.write(self.look,json.dumps(latest,indent=2)+'\n')
            reloads={}
            live_changes=[p for p in changed if Path(p).name not in ('hyprlock.conf','lockscreen-state.json')]
            if reload and not self.preview and (live_changes or force or install):reloads=self.reload(palette,prefs)
            report={'ok':True,'signature':signature,'wallpaper':str(path),'sourceColor':palette['roles']['source'],'accent':palette['roles']['accent'],'variant':palette['variant'],'changedFiles':len(changed),'reloads':reloads,'updated':time.time(),'pendingApps':self.pending,'restartFor':['Firefox chrome','OpenCode theme selection','cached Qt/Foot/btop/Yazi instances'],'message':'Wallpaper colours applied'}
            self.write(self.root/'status.json',json.dumps(report,indent=2)+'\n')
            return report
