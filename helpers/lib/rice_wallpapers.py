"""Wallpaper catalogue, imports and thumbnail cache.

Extracted from rice-stage so the CLI is a thin dispatcher and the catalogue
logic can be tested without a compositor.
"""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time

from rice_settings import IMAGE_SUFFIXES, atomic_write

HOME = Path.home()


def wallpapers():
    from PIL import Image
    directory = Path(os.environ.get('RICE_WALLPAPER_ROOT',HOME / "Pictures/wallpapers"))
    files = sorted((p for p in directory.rglob("*") if p.is_file() and p.suffix.lower() in IMAGE_SUFFIXES), key=lambda p: str(p).casefold()) if directory.exists() else []
    cache=Path(os.environ.get('XDG_CACHE_HOME',HOME/'.cache'))/'rice/thumbnails'
    cache.mkdir(parents=True,exist_ok=True)
    rows=[]
    metadata_path=cache.parent/'wallpaper-metadata.json'
    try:metadata=json.loads(metadata_path.read_text())
    except (OSError,ValueError):metadata={}
    refreshed={}
    for p in files:
        try:stat=p.stat()
        except OSError:continue
        key=hashlib.sha256((str(p.resolve())+str(stat.st_mtime_ns)).encode()).hexdigest()
        thumb=cache/(key+'.jpg')
        cached=thumb.exists()
        info=metadata.get(key)
        if info is None:
            try:
                with Image.open(p) as image:info={'width':image.width,'height':image.height}
            except (OSError,ValueError,Image.DecompressionBombError):info={'width':0,'height':0}
        refreshed[key]=info
        rows.append({'path':str(p.resolve()),'url':thumb.as_uri() if cached else p.resolve().as_uri(),'cached':cached,'name':p.stem.replace('_',' '),'filename':p.name,'folder':str(p.parent.relative_to(directory)),'modified':stat.st_mtime,'bytes':stat.st_size,**info})
    if refreshed!=metadata:atomic_write(metadata_path,json.dumps(refreshed))
    # A compact catalogue lets the picker paint instantly instead of waiting
    # for Python to re-stat every wallpaper each time it opens.
    try:atomic_write(cache.parent/'wallpapers.json',json.dumps(rows,separators=(',',':')))
    except OSError:pass
    return rows

def import_wallpapers(paths=None):
    if paths is None:
        if os.environ.get('RICE_STAGE_PREVIEW')=='1':return {'ok':True,'cancelled':True,'message':'Import dialog disabled in isolated tests'}
        child=subprocess.Popen(['zenity','--file-selection','--multiple','--separator=\x1f','--title=Add wallpapers','--file-filter=Images | *.png *.jpg *.jpeg *.webp'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        previous=signal.getsignal(signal.SIGTERM)
        def cancel(signum,frame):
            child.terminate();raise SystemExit(1)
        signal.signal(signal.SIGTERM,cancel)
        try:output,error=child.communicate()
        finally:signal.signal(signal.SIGTERM,previous)
        if child.returncode:return {'ok':True,'cancelled':True,'message':'Import cancelled'}
        paths=output.strip().split('\x1f')
    from PIL import Image
    if not isinstance(paths,list) or not all(isinstance(p,str) for p in paths):raise ValueError('Expected a list of image paths')
    directory=Path(os.environ.get('RICE_WALLPAPER_ROOT',HOME/'Pictures/wallpapers'));target=directory/'Imported';target.mkdir(parents=True,exist_ok=True)
    added=[]
    for value in paths:
        path=Path(value).expanduser().resolve()
        if not path.is_file() or path.suffix.lower() not in IMAGE_SUFFIXES:raise ValueError('Choose PNG, JPEG or WebP image files')
        with Image.open(path) as image:image.verify()
        if path.is_relative_to(directory.resolve()):added.append(str(path));continue
        destination=target/path.name;number=2
        while destination.exists():destination=target/(path.stem+f' ({number})'+path.suffix);number+=1
        shutil.copy2(path,destination);added.append(str(destination))
    return {'ok':True,'paths':added,'message':f'{len(added)} images added to the wallpaper library'}

def thumbnails():
    runtime=Path(os.environ.get('XDG_RUNTIME_DIR',f'/run/user/{os.getuid()}'))
    with (runtime/'rice-thumbnails.lock').open('w') as lock:
        # Wait for an in-flight warmup instead of returning an empty result.
        # The picker starts its catalogue only after this returns, so every
        # carousel thumbnail is on disk and cached before the ring is built.
        fcntl.flock(lock,fcntl.LOCK_EX)
        return thumbnails_unlocked()

def thumbnails_unlocked():
    from PIL import Image, ImageOps
    os.nice(10)
    if shutil.which('ionice'):
        try:
            subprocess.run(['ionice','-c','2','-n','7','-p',str(os.getpid())],
                           capture_output=True, timeout=3, check=False)
        except (OSError, subprocess.TimeoutExpired):
            pass  # Scheduling support must not prevent thumbnail generation.
    cache=Path(os.environ.get('XDG_CACHE_HOME',HOME/'.cache'))/'rice/thumbnails'
    cache.mkdir(parents=True,exist_ok=True)
    for row in wallpapers():
        p=Path(row['path']);key=hashlib.sha256((str(p)+str(p.stat().st_mtime_ns)).encode()).hexdigest()
        target=cache/(key+'.jpg')
        if not target.exists():
            tmp=target.with_suffix('.tmp.jpg')
            try:
                with Image.open(p) as source:
                    source.thumbnail((720,480))
                    thumb=ImageOps.fit(ImageOps.exif_transpose(source).convert('RGB'),(360,240))
                    thumb.save(tmp,'JPEG',quality=80)
                tmp.replace(target)
            except (OSError,ValueError):tmp.unlink(missing_ok=True)
    # Rebuild the catalogue with cached URLs for the next instant open.
    try:wallpapers()
    except (OSError,ValueError):pass
    return {'ok':True}
