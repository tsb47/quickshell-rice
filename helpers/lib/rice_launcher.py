"""Shared desktop-matched Fuzzel rendering for theme updates and launcher previews."""
import re

def section(text,name,values):
    pattern=re.compile(r'(?ms)^\['+re.escape(name)+r'\]\s*\n(.*?)(?=^\[|\Z)')
    match=pattern.search(text);body=match.group(1) if match else ''
    for key,value in values.items():
        line=re.compile(r'(?m)^\s*'+re.escape(key)+r'\s*=.*$')
        replacement=key+'='+str(value)
        body=line.sub(lambda _:replacement,body) if line.search(body) else body.rstrip()+'\n'+replacement+'\n'
    replacement='['+name+']\n'+body.strip()+'\n\n'
    return text[:match.start()]+replacement+text[match.end():] if match else text.rstrip()+'\n\n'+replacement

def render_launcher(text,palette,prefs):
    c=palette['roles']
    styles={'compact':(36,7,11,12,8,6,8),'comfortable':(48,10,12,16,10,8,10),'spotlight':(60,9,15,24,16,12,18),'minimal':(42,6,12,14,10,6,4),'wide':(72,12,12,20,12,10,12)}
    style=prefs.get('launcher_style','comfortable')
    if style=='desktop':style='compact' if prefs.get('bar_height',38)<=32 else 'comfortable'
    width,lines,size,hpad,vpad,inner,radius=styles.get(style,styles['comfortable'])
    if prefs.get('launcher_custom_size',False):width=prefs.get('launcher_width',48);lines=prefs.get('launcher_rows',10)
    border=1
    if prefs.get('launcher_link_geometry',True):radius=prefs.get('rounding',10);border=prefs.get('border_size',1)
    family=prefs.get('mono_font_family','JetBrainsMono Nerd Font') if prefs.get('launcher_font','mono')=='mono' else prefs.get('ui_font_family','Noto Sans')
    theme=prefs.get('launcher_theme','wallpaper')
    bg=c['bg'];fg=c['text'];selected=c['selected'];selected_fg=fg;accent=c['accent'];muted=c['faint'];outline=c['border']
    alpha='df' if theme=='glass' else 'ff' if theme in ('contrast','light','monochrome') else 'f2'
    if theme=='contrast':selected=accent;selected_fg=c.get('onAccent',c['bg']);border=max(2,border)
    elif theme=='light':bg=c['text'];fg=c['bg'];muted=c['border'];accent=c['selected']
    elif theme=='monochrome':accent=fg;selected=fg;selected_fg=bg
    icons=prefs.get('launcher_icons',True) and style!='minimal'
    main={'font':family+':size='+str(size),'width':width,'lines':lines,'horizontal-pad':hpad,'vertical-pad':vpad,'inner-pad':inner,'anchor':prefs.get('launcher_position','center'),'y-margin':80 if prefs.get('launcher_position')=='top' else 0,'icons-enabled':'yes' if icons else 'no','match-counter':'yes' if prefs.get('launcher_counter',True) else 'no','match-mode':prefs.get('launcher_match','fzf'),'placeholder':'Search applications…'}
    colors={'background':bg[1:]+alpha,'text':fg[1:]+'ff','prompt':accent[1:]+'ff','placeholder':muted[1:]+'ff','input':fg[1:]+'ff','match':accent[1:]+'ff','selection':selected[1:]+'ff','selection-text':selected_fg[1:]+'ff','selection-match':selected_fg[1:]+'ff','counter':muted[1:]+'ff','border':outline[1:]+'ff'}
    return section(section(section(text,'main',main),'colors',colors),'border',{'radius':radius,'width':border})
