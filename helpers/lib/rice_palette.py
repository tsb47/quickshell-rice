"""Local wallpaper extraction with Matugen and contrast-checked semantic roles."""
import colorsys
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

VERSION = 4
HEX = re.compile(r'^#[0-9a-fA-F]{6}$')
VARIANTS = {'tonal': 'scheme-tonal-spot', 'vibrant': 'scheme-vibrant', 'expressive': 'scheme-expressive', 'muted': 'scheme-neutral'}


def atomic(path, text, mode=0o644):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.is_file() and path.read_text() == text:
        return False
    fd, temporary = tempfile.mkstemp(dir=path.parent, prefix=path.name + '.')
    try:
        with os.fdopen(fd, 'w') as file:
            file.write(text)
            file.flush()
            os.fsync(file.fileno())
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary): os.unlink(temporary)
    return True


def rgb(value):
    return tuple(int(value[i:i+2], 16) for i in (1, 3, 5))


def mix(a, b, amount):
    return '#%02x%02x%02x' % tuple(round(x*(1-amount)+y*amount) for x,y in zip(rgb(a),rgb(b)))


def hsl_hex(hue, saturation, lightness):
    r, g, b = colorsys.hls_to_rgb(hue % 1.0, lightness, saturation)
    return '#%02x%02x%02x' % (round(r*255), round(g*255), round(b*255))


def artistic_highlight(source, mode):
    """A curated split-complement: warm light for cool walls, cool light for warm walls."""
    r, g, b = rgb(source)
    hue, light, saturation = colorsys.rgb_to_hls(r/255, g/255, b/255)
    hue *= 360
    if saturation < 0.12:
        target = 36 if mode == 'dark' else 194
        sat = 0.56 if mode == 'dark' else 0.40
        value = 0.69
    elif 130 <= hue <= 330:
        target = 34 + ((hue - 130) / 200) * 20
        sat = 0.64
        value = 0.68
    else:
        degrees = hue % 360
        target = 190 + ((degrees if degrees < 130 else degrees - 360) / 130) * 24
        sat = 0.46
        value = 0.70
    candidate = hsl_hex(target / 360, sat, value)
    return mix(candidate, source, 0.10)


def luminance(value):
    channels = [v/255 for v in rgb(value)]
    channels = [v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4 for v in channels]
    return sum(a*b for a,b in zip(channels,(.2126,.7152,.0722)))


def contrast(a, b):
    low, high = sorted((luminance(a), luminance(b)))
    return (high+.05)/(low+.05)


def image_is_light(path):
    try:
        from PIL import Image, ImageStat
        with Image.open(path) as image:
            thumb = image.convert('RGB')
            thumb.thumbnail((64, 64))
            red, green, blue = ImageStat.Stat(thumb).mean
        return (0.2126*red + 0.7152*green + 0.0722*blue) / 255 > 0.6
    except Exception:
        return False


def wallpaper_luma(path, columns=32, rows=18):
    """Coarse luminance grid + busyness so widgets can adapt to the wallpaper
    region behind them. Never raises; returns None if sampling is unavailable."""
    try:
        from PIL import Image
        import numpy as np
        with Image.open(path) as image:
            thumb = image.convert('L').resize((columns, rows), Image.BILINEAR)
            values = np.asarray(thumb, dtype='float32') / 255.0
        mean = float(values.mean())
        gx = float(np.abs(np.diff(values, axis=1)).mean()) if columns > 1 else 0.0
        gy = float(np.abs(np.diff(values, axis=0)).mean()) if rows > 1 else 0.0
        busy = max(0.0, min(1.0, (gx + gy) * 5.0))
        return {
            'w': columns, 'h': rows,
            'mean': round(mean, 4), 'busy': round(busy, 4),
            'grid': [int(round(v * 255)) for v in values.flatten()],
        }
    except Exception:
        return None


def readable(color, backgrounds, ratio=4.5):
    average = sum(luminance(bg) for bg in backgrounds) / max(1, len(backgrounds))
    target = '#000000' if average > 0.5 else '#ffffff'
    for amount in range(101):
        candidate = mix(color, target, amount/100)
        if min(contrast(candidate, bg) for bg in backgrounds) >= ratio:
            return candidate
    return target


def matugen_capture(command, environment):
    """Run matugen with file-backed output rather than pipes.

    The preview helper is a child of the wallpaper picker, and the shell tears
    that picker down when it closes, taking the Python parent with it. Pipes die
    with that parent, leaving matugen writing to a reader-less pipe: it panics on
    EPIPE and aborts with SIGABRT. Regular files survive a dead parent, so an
    orphaned matugen simply finishes and exits.
    """
    with tempfile.TemporaryFile() as out, tempfile.TemporaryFile() as err:
        result = subprocess.run(command, stdout=out, stderr=err, timeout=30, env=environment)
        out.seek(0); err.seek(0)
        return result.returncode, out.read().decode('utf-8','replace'), err.read().decode('utf-8','replace')


def extract(wallpaper, preferences, cache):
    wallpaper = Path(wallpaper).expanduser().resolve(strict=True)
    stat = wallpaper.stat()
    variant = preferences.get('theme_variant', 'tonal')
    variant = variant if variant in VARIANTS else 'tonal'
    mode_pref = preferences.get('theme_mode', 'auto')
    mode_pref = mode_pref if mode_pref in ('auto', 'dark', 'light') else 'auto'
    index = max(0, min(4, int(preferences.get('theme_source', 0))))
    identity = json.dumps([VERSION,str(wallpaper),stat.st_mtime_ns,stat.st_size,variant,index,mode_pref])
    key = hashlib.sha256(identity.encode()).hexdigest()
    cache = Path(cache)
    target = cache / (key + '.json')
    if target.exists():
        value = json.loads(target.read_text())
        if value.get('version') == VERSION:
            return value
    mode = ('light' if image_is_light(wallpaper) else 'dark') if mode_pref == 'auto' else mode_pref
    command = ['matugen','image',str(wallpaper),'--dry-run','--json','hex','--mode',mode,'--type',VARIANTS[variant],'--source-color-index',str(index)]
    environment={**os.environ,'RAYON_NUM_THREADS':'2'}
    returncode,stdout,stderr=matugen_capture(command,environment)
    actual_index = index
    if returncode and index:
        command[-1] = '0'; actual_index = 0
        returncode,stdout,stderr=matugen_capture(command,environment)
    if returncode:
        raise RuntimeError('Wallpaper colour extraction failed: '+stderr.strip()[:400])
    decoded = json.loads(stdout)
    colors = {name: value[mode]['color'].lower() for name,value in decoded['colors'].items()}
    if not all(HEX.fullmatch(value) for value in colors.values()):
        raise ValueError('Matugen returned an invalid colour.')
    roles = {
        'bg':colors['background'], 'panel':colors['surface_container_low'],
        'surface':colors['surface_container'], 'surfaceHi':colors['surface_container_high'],
        'hover':colors['surface_container_highest'], 'border':colors['outline_variant'],
        'text':colors['on_surface'], 'subtext':colors['on_surface_variant'],
        'accent':colors['primary'], 'onAccent':colors['on_primary'],
        'secondary':colors['secondary'], 'tertiary':colors['tertiary'],
        'selected':colors['primary_container'], 'red':colors['error'],
        'green':mix('#9ed7b0',colors['primary'],.08),
        'yellow':mix('#efc884',colors['primary'],.08),
        'source':colors['source_color']
    }
    backgrounds = [roles[k] for k in ('bg','panel','surface','surfaceHi','hover','selected')]
    for name in ('text','subtext','accent','secondary','tertiary','red','green','yellow'):
        roles[name] = readable(roles[name], backgrounds)
    roles['faint'] = readable(mix(roles['text'],roles['bg'],.35), backgrounds)
    roles['highlight'] = readable(artistic_highlight(colors['source_color'], mode), backgrounds, 3.0)
    roles['highlightSoft'] = mix(roles['highlight'], roles['bg'], .45)
    # Preserve semantic warning/error hues while harmonizing the rest of ANSI.
    ansi = [roles['surfaceHi'],roles['red'],roles['green'],roles['yellow'],roles['accent'],roles['tertiary'],roles['secondary'],roles['text']]
    ansi += [roles['faint']] + [mix(color,roles['text'],.16) for color in ansi[1:7]] + [roles['text']]
    value = {'version':VERSION,'key':key,'wallpaper':str(wallpaper),'variant':variant,'mode':mode,'sourceIndex':actual_index,'roles':roles,'ansi':ansi,'luma':wallpaper_luma(wallpaper)}
    atomic(target,json.dumps(value,indent=2)+'\n')
    return value
