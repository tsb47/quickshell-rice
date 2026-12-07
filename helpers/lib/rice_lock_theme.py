"""Desktop-matched Hyprlock visuals; authentication remains Hyprlock/PAM."""
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import tempfile
from functools import lru_cache

VERSION=3
BACKGROUND_VERSION=1

def theme_root():
    return Path(os.environ.get('XDG_CONFIG_HOME',Path.home()/'.config'))/'rice/theme'

def font(value,fallback):
    return value if isinstance(value,str) and re.fullmatch(r'[\w .+\-]{1,100}',value) else fallback

def clock_settings(prefs):
    value=prefs.get('bar_widget_settings',{}).get('clock',{})
    return {'format24':value.get('format24',True) is not False,'seconds':value.get('seconds',False) is True,'zone':'utc' if value.get('zone')=='utc' else 'local'}

def relevant(prefs,wallpaper):
    return {'version':VERSION,'wallpaper':str(wallpaper),'fit':prefs.get('wallpaper_fit','crop'),
            **{k:prefs.get(k) for k in ('blur','blur_size','blur_passes','rounding','border_size','shadows','animations_enabled','animate_ui','animation_duration','lock_style')},'clock':clock_settings(prefs)}

def atomic(path,data):
    path=Path(path);path.parent.mkdir(parents=True,exist_ok=True)
    if path.exists() and path.read_bytes()==data:return False
    fd,temp=tempfile.mkstemp(dir=path.parent,prefix=path.name+'.')
    try:
        with os.fdopen(fd,'wb') as out:out.write(data)
        os.chmod(temp,0o600);os.replace(temp,path)
    finally:
        if os.path.exists(temp):os.unlink(temp)
    return True

@lru_cache(maxsize=1)
def shade_mask():
    from PIL import Image
    horizontal=[.22+.59*math.exp(-((x/239-.5)/.23)**2/2) for x in range(240)]
    vertical=[.05*abs(y/134-.5)*2 for y in range(135)]
    mask=Image.new('L',(240,135))
    mask.putdata([round(min(.88,x+y)*255) for y in vertical for x in horizontal])
    return mask

def prepare_background(palette,prefs,root=None):
    root=Path(root or theme_root());target=root/'lockscreen-background.png';meta=root/'lockscreen-background.json'
    wallpaper=Path(prefs.get('wallpaper') or palette.get('wallpaper','')).expanduser()
    try:
        stat=wallpaper.stat();stamp=[stat.st_mtime_ns,stat.st_size]
    except OSError:stamp=None
    c=palette['roles']
    values=[BACKGROUND_VERSION,str(wallpaper),stamp,c['bg'],prefs.get('wallpaper_fit','crop'),prefs.get('blur',False),prefs.get('blur_size',4),prefs.get('blur_passes',1)]
    key=hashlib.sha256(json.dumps(values,sort_keys=True).encode()).hexdigest()
    try:
        previous=json.loads(meta.read_text())
        if previous.get('key')==key and target.exists():return {**previous,'cached':True}
    except (OSError,ValueError):pass
    from PIL import Image, ImageOps, ImageFilter, ImageColor
    width,height=1920,1080;available=False
    try:
        with Image.open(wallpaper) as original:
            original.thumbnail((3840,2160));image=ImageOps.exif_transpose(original).convert('RGB')
            if prefs.get('wallpaper_fit')=='fit':
                fitted=ImageOps.contain(image,(width,height),Image.Resampling.LANCZOS)
                image=Image.new('RGB',(width,height),'black');image.paste(fitted,((width-fitted.width)//2,(height-fitted.height)//2))
            else:image=ImageOps.fit(image,(width,height),Image.Resampling.LANCZOS)
            available=True
    except (OSError,ValueError,Image.DecompressionBombError):image=Image.new('RGB',(width,height),c['bg'])
    if prefs.get('blur',False):
        radius=min(12,max(1,float(prefs.get('blur_size',4))*.7*math.sqrt(max(1,int(prefs.get('blur_passes',1))))))
        image=image.filter(ImageFilter.GaussianBlur(radius))
    # Central shading protects readability while retaining scenery at the edges.
    mask=shade_mask().resize((width,height),Image.Resampling.BICUBIC)
    image=Image.composite(Image.new('RGB',(width,height),ImageColor.getrgb(c['bg'])),image,mask)
    out=io.BytesIO();image.save(out,format='PNG',compress_level=4);atomic(target,out.getvalue())
    state={'key':key,'wallpaper':str(wallpaper),'sourceAvailable':available,'width':width,'height':height}
    atomic(meta,(json.dumps(state,indent=2)+'\n').encode())
    return {**state,'cached':False}

def block(name,values):
    entries=values.items() if isinstance(values,dict) else values
    return name+' {\n'+''.join('    '+key+' = '+str(value)+'\n' for key,value in entries)+'}\n\n'

def render_lock(palette,prefs,root=None):
    root=Path(root or theme_root());c=palette['roles'];clock=clock_settings(prefs)
    prepared=str(root/'lockscreen-background.png')
    ui=font(prefs.get('ui_font_family'),'Noto Sans');mono=font(prefs.get('mono_font_family'),'JetBrainsMono Nerd Font')
    radius=max(0,min(32,int(prefs.get('rounding',10))));border=max(1,min(3,int(prefs.get('border_size',2))))
    enabled='true' if prefs.get('animations_enabled',True) and prefs.get('animate_ui',True) else 'false'
    helper='exec '+str(Path.home()/'.local/bin/rice-lock-info')
    switch_cmd=str(Path.home()/'.local/bin/rice-lock')+' switch-user'
    date_format='%A, %d %B %Y'+(' · UTC' if clock['zone']=='utc' else '')
    rgb=lambda role:'rgb('+c[role].lstrip('#')+')'
    rgba=lambda role,alpha='ff':'rgba('+c[role].lstrip('#')+alpha+')'
    time_text='$TIME' if clock['format24'] else '$TIME12'
    if clock['seconds']:time_text="cmd[update:1000] exec /usr/bin/date '"+('+%H:%M:%S' if clock['format24'] else '+%-I:%M:%S %p')+"'"
    if (prefs.get('lock_style') or 'quiet-glass') == 'minimal':
        centre={'monitor':'','halign':'center','valign':'center'}
        date_format='%A, %d %B'+(' · UTC' if clock['zone']=='utc' else '')
        text='# Minimal — generated from the current desktop theme.\n\n'
        text+=block('general',{'hide_cursor':'false','immediate_render':'true','ignore_empty_input':'true'})
        text+='auth {\n    pam {\n        enabled = true\n        module = omarchy-lock-password\n    }\n    fingerprint {\n        enabled = true\n        retry_delay = 800\n    }\n}\n\n'
        text+=block('animations',[('enabled','false')])
        text+=block('background',{'monitor':'','path':prepared,'color':rgb('bg'),'blur_passes':0,'blur_size':0,'noise':0,'contrast':1.0,'brightness':1.0,'vibrancy':0})
        text+=block('label',{**centre,'text':time_text,'color':rgb('text'),'font_size':96,'font_family':mono,'position':'0, 12%','text_align':'center','zindex':2})
        text+=block('label',{**centre,'text':"cmd[update:60000] exec /usr/bin/date '+"+date_format+"'",'color':rgb('subtext'),'font_size':15,'font_family':ui,'position':'0, 3%','text_align':'center','zindex':2})
        text+=block('label',{**centre,'text':'Session locked · <b>$USER</b>','color':rgb('subtext'),'font_size':14,'font_family':ui,'position':'0, -3%','text_align':'center','zindex':2})
        text+=block('label',{**centre,'text':'\uf007  Change user','color':rgb('accent'),'font_size':13,'font_family':mono,'position':'0, -20%','text_align':'center','zindex':2,'onclick':switch_cmd})
        text+=block('input-field',{**centre,'size':'24%, 5%','outline_thickness':1,'inner_color':rgba('surface'),'outer_color':rgba('accent'),'check_color':rgba('green'),'fail_color':rgba('red'),'capslock_color':rgba('yellow'),'font_color':rgb('text'),'font_family':ui,'rounding':radius,'placeholder_text':'Password','check_text':'Checking…','fail_text':'$PAMFAIL$FPRINTFAIL','fade_on_empty':'false','hide_input':'false','dots_size':.22,'dots_spacing':.24,'dots_center':'true','position':'0, -12%','zindex':3})
        state={'design':'Minimal','version':VERSION,'wallpaper':prefs.get('wallpaper') or palette.get('wallpaper'),'accent':c['accent'],'uiFont':ui,'clockFont':mono,'clockZone':clock['zone'],'clock24':clock['format24'],'rounding':radius}
        return {'hyprlock.conf':text,'lockscreen-state.json':json.dumps(state,indent=2)+'\n'}
    text='# Quiet Glass — generated from the current desktop theme.\n# rice-lock retains compositor verification and --grace 0.\n\n'
    text+=block('general',{'hide_cursor':'false','fractional_scaling':2,'immediate_render':'true'})
    text+='auth {\n    pam {\n        enabled = true\n        module = omarchy-lock-password\n    }\n    fingerprint {\n        enabled = true\n        retry_delay = 800\n    }\n}\n\n'
    text+=block('animations',[('enabled',enabled),('bezier','riceLock, 0.16, 1, 0.3, 1'),('animation','fadeIn, 0, 1, riceLock'),('animation','fadeOut, 0, 1, riceLock'),('animation','inputFieldColors, 1, 1, riceLock'),('animation','inputFieldDots, 1, 1, riceLock'),('animation','inputFieldWidth, 1, 1, riceLock')])
    text+=block('background',{'monitor':'','path':prepared,'color':rgb('bg'),'blur_passes':0,'blur_size':0,'noise':0,'contrast':1.0,'brightness':1.0,'vibrancy':0})
    centre={'monitor':'','halign':'center','valign':'center'}
    text+=block('shape',{**centre,'size':'72, 3','color':rgb('accent'),'rounding':1,'position':'0, 30%','zindex':1})
    text+=block('shape',{**centre,'size':'34%, 24%','color':rgba('panel','f5'),'border_size':1,'border_color':rgba('border'),'rounding':radius,'position':'0, -12%','shadow_passes':2 if prefs.get('shadows',True) else 0,'shadow_size':8,'shadow_color':'rgba(00000066)','zindex':1})
    labels=[(time_text,'text',72,mono,'0, 21%'),("cmd[update:60000] exec /usr/bin/date '+"+date_format+"'",'text',16,ui,'0, 11%'),('Session locked · <b>$USER</b>','text',14,ui,'0, -5%'),('Keyboard: $LAYOUT','subtext',12,ui,'0, -18%'),('cmd[update:2000] '+helper+' caps','yellow',12,ui,'0, -21.5%'),('Type your password, then press Enter','text',12,ui,'0, -30%'),('Esc or Ctrl+U clears the field','subtext',11,ui,'0, -33.5%')]
    for value,role,size,family,position in labels:
        widget={**centre,'text':value,'color':rgb(role),'font_size':size,'font_family':family,'position':position,'text_align':'center','zindex':2}
        if value.startswith('Keyboard:'):
            widget['text']='<u>'+value+'</u>';widget['onclick']='hyprctl switchxkblayout all next'
        text+=block('label',widget)
    text+=block('label',{**centre,'text':'\uf007  Change user','color':rgb('accent'),'font_size':13,'font_family':mono,'position':'0, -40%','text_align':'center','zindex':2,'onclick':switch_cmd})
    text+=block('input-field',{**centre,'size':'28%, 6%','outline_thickness':border,'inner_color':rgba('surface'),'outer_color':rgba('accent')+' '+rgba('tertiary')+' 25deg','check_color':rgba('green'),'fail_color':rgba('red'),'capslock_color':rgba('yellow'),'font_color':rgb('text'),'font_family':ui,'rounding':radius,'placeholder_text':'Password','check_text':'Checking…','fail_text':'$PAMFAIL$FPRINTFAIL','fade_on_empty':'false','hide_input':'false','dots_size':.22,'dots_spacing':.24,'dots_center':'true','position':'0, -12%','zindex':3})
    text+=block('label',{**centre,'valign':'bottom','text':'cmd[update:30000] '+helper+' battery','color':rgb('subtext'),'font_size':12,'font_family':ui,'position':'0, 32','zindex':2})
    state={'design':'Quiet Glass','version':VERSION,'wallpaper':prefs.get('wallpaper') or palette.get('wallpaper'),'accent':c['accent'],'uiFont':ui,'clockFont':mono,'clockZone':clock['zone'],'clock24':clock['format24'],'rounding':radius}
    return {'hyprlock.conf':text,'lockscreen-state.json':json.dumps(state,indent=2)+'\n'}

def render_preview(palette,prefs,root,output):
    """Illustrative image from the same geometry, never an authentication surface."""
    from PIL import Image, ImageDraw, ImageFont
    import subprocess
    from datetime import datetime,timezone
    if (prefs.get('lock_style') or 'quiet-glass') == 'minimal':
        w,h=1920,1080;scale=w/1600;c=palette['roles']
        ui=font(prefs.get('ui_font_family'),'Noto Sans');mono=font(prefs.get('mono_font_family'),'JetBrainsMono Nerd Font')
        image=Image.new('RGBA',(w,h),c['bg']);draw=ImageDraw.Draw(image)
        def face(family,size):
            path=subprocess.check_output(['fc-match','-f','%{file}',family],text=True).strip()
            return ImageFont.truetype(path,round(size*scale))
        clock=clock_settings(prefs);now=datetime.now(timezone.utc) if clock['zone']=='utc' else datetime.now()
        radius=max(0,min(32,int(prefs.get('rounding',10))))*scale
        draw.text((w/2,h*.42),now.strftime('%H:%M' if clock['format24'] else '%I:%M %p'),font=face(mono,96),fill=c['text'],anchor='mm')
        draw.text((w/2,h*.52),now.strftime('%A, %d %B')+(' · UTC' if clock['zone']=='utc' else ''),font=face(ui,15),fill=c['subtext'],anchor='mm')
        draw.rounded_rectangle((w*.38,h*.58,w*.62,h*.64),radius=radius,fill=c['surface'],outline=c['accent'],width=max(1,round(scale)))
        draw.text((w/2,h*.61),'Password',font=face(ui,16),fill=c['text'],anchor='mm')
        draw.text((w/2,h-30),'DESIGN PREVIEW — this image does not lock the screen',font=face(ui,12),fill=c['accent'],anchor='mm')
        image.convert('RGB').save(output);return
    image=Image.open(Path(root)/'lockscreen-background.png').convert('RGBA');w,h=image.size;c=palette['roles'];scale=w/1600
    draw=ImageDraw.Draw(image)
    def face(family,size):
        path=subprocess.check_output(['fc-match','-f','%{file}',family],text=True).strip()
        return ImageFont.truetype(path,round(size*scale))
    ui=font(prefs.get('ui_font_family'),'Noto Sans');mono=font(prefs.get('mono_font_family'),'JetBrainsMono Nerd Font')
    def label(value,y,size,role='text',family=None):draw.text((w/2,y),value,font=face(family or ui,size),fill=c[role],anchor='mm')
    radius=max(0,min(32,int(prefs.get('rounding',10))))*scale
    draw.rounded_rectangle((w*.5-36*scale,h*.2-1.5*scale,w*.5+36*scale,h*.2+1.5*scale),radius=scale,fill=c['accent'])
    clock=clock_settings(prefs);now=datetime.now(timezone.utc) if clock['zone']=='utc' else datetime.now()
    label(now.strftime('%H:%M' if clock['format24'] else '%I:%M %p'),h*.29,72,family=mono)
    label(now.strftime('%A, %d %B %Y')+(' · UTC' if clock['zone']=='utc' else ''),h*.39,16)
    draw.rounded_rectangle((w*.33,h*.5,w*.67,h*.74),radius=radius,fill=c['panel'],outline=c['border'],width=max(1,round(scale)))
    label('Session locked · '+os.environ.get('USER','user'),h*.55,14)
    draw.rounded_rectangle((w*.36,h*.59,w*.64,h*.65),radius=radius,fill=c['surface'],outline=c['accent'],width=max(1,round(prefs.get('border_size',2)*scale)))
    label('Password',h*.62,16);label('Keyboard: English (US)',h*.68,12,'subtext')
    label('Type your password, then press Enter',h*.80,12);label('Esc or Ctrl+U clears the field',h*.835,11,'subtext')
    label('DESIGN PREVIEW — this image does not lock the screen',h-30,12,'accent')
    image.convert('RGB').save(output)
