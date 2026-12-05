"""Convert Poly Haven RGBE panoramas to tone-mapped mobile textures."""
from io import BytesIO
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageFilter

def rgbe(path):
    f = BytesIO(path.read_bytes())
    while f.readline().strip():
        pass
    y, h, x, w = f.readline().decode().split()
    assert y == "-Y" and x == "+X"
    w, h = int(w), int(h)
    rows = np.zeros((h, 4, w), np.uint8)
    for i in range(h):
        m, n, ww, ww2 = f.read(4)
        assert [m, n] == [2, 2] and ww*256+ww2 == w
        for chan in range(4):
            j = 0
            while j < w:
                code = f.read(1)[0]
                if code > 128:
                    size = code - 128
                    rows[i, chan, j:j+size] = f.read(1)[0]
                else:
                    size = code
                    rows[i, chan, j:j+size] = np.frombuffer(f.read(size), np.uint8)
                j += size
    exponent = rows[:, 3:4, :].astype(np.int32) - 136
    rgb = rows[:, :3, :].astype(np.float32) * np.exp2(exponent)
    return np.moveaxis(rgb, 1, -1)

def linear_srgb(value):
    return np.where(value <= .0031308, value * 12.92, 1.055 * np.maximum(value, 0) ** (1 / 2.4) - .055)

def smooth(x):
    t = np.clip(x, 0, 1)
    return t*t*(3-2*t)

src,out = (Path(s) for s in sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
for key, asset, target, tone in [
        ("dawn","qwantani_sunrise_puresky",.30,[1.03,1.0,1.05]),
        ("day","kloppenheim_03_puresky",.56,[.955,1.015,1.045]),
        ("dusk","qwantani_sunset_puresky",.34,[1.09,.98,.95]),
        ("night","qwantani_moonrise_puresky",.020,[.76,.96,1.37])]:
    rgb = rgbe(src/(asset+".hdr"))
    h,w,_ = rgb.shape
    # Anchor daytime exposure in the photographic sky, not a few sun pixels.
    l = rgb @ np.array([.2126,.7152,.0722],np.float32)
    reference = np.percentile(l[h//6:h//2-10],50)
    rgb *= (target/max(reference,1e-8))*np.array(tone,np.float32)
    # A gentle shoulder keeps blue skies and cloud structure at a compact sRGB precision.
    l2 = rgb @ np.array([.2126,.7152,.0722],np.float32)
    compress = 1/(1+np.maximum(l2-.18,0)*(.77 if key!="night" else .91))
    rgb = rgb*compress[...,None]
    # Only use the authentic sky above the horizon. Extend a softened strip down
    # towards a neutral nadir so unrelated real scenery never appears in-game.
    rim_strip = rgb[h//2-18:h//2-5].mean(axis=0)
    padded = np.concatenate([rim_strip[-64:],rim_strip,rim_strip[:64]])
    rgb_strip = Image.fromarray(np.uint8(np.clip(linear_srgb(padded),0,1)*255)[None,:,:]).resize((w+128,1))
    rim_strip = np.asarray(rgb_strip.filter(ImageFilter.GaussianBlur(12))).astype(np.float32)[0,64:64+w]/255
    nadir=np.array({"day":[.33,.43,.50], "dawn":[.35,.33,.41],
                    "dusk":[.38,.29,.35], "night":[.034,.052,.095]}[key])
    ldr = np.clip(linear_srgb(rgb),0,1)
    for y in range(h//2-10,h):
        t=smooth((y/(h-1)-.495)*3.1)
        fromrim=(1-t)*rim_strip+t*nadir
        if y<h//2:
            q=smooth((y-(h//2-10))/10)
            ldr[y]=(1-q)*ldr[y]+q*fromrim
        else:
            ldr[y]=fromrim
    im = Image.fromarray(np.uint8(np.round(np.clip(ldr,0,1)*255)))
    im.save(out/(key+".jpg"),quality=89,subsampling=0,optimize=True)
    visible = l[:h//2-6]
    my,mx = np.unravel_index(visible.argmax(),visible.shape)
    print(key,"reference %.7f"%reference,"peak uv",round(mx/w,3),round(my/h,3))
