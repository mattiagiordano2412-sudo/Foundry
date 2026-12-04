"""Generate seamless, packed scalar textures for Foundry's native materials."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SIZE = 512
OUT = Path(__file__).resolve().parents[2] / "assets/environment/detail"
RNG = np.random.default_rng(815507)
Y, X = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
TAU = np.pi * 2


def field(period):
    """Wrap the control grid before interpolating, including across both seams."""
    values = RNG.random((period, period), dtype=np.float32)
    ix = np.floor(X * period).astype(np.int32)
    iy = np.floor(Y * period).astype(np.int32)
    a, b = X * period - ix, Y * period - iy
    a, b = a*a*(3-2*a), b*b*(3-2*b)
    jx, jy = (ix+1) % period, (iy+1) % period
    return ((1-a)*(1-b)*values[iy, ix] + a*(1-b)*values[iy, jx]
            + a*b*values[jy, jx] + (1-a)*b*values[jy, ix])


def normalized(values):
    return np.clip(values, 0, 1)


def pack(name, *channels):
    data = np.uint8(np.round(normalized(np.stack(channels, axis=2))*255))
    Image.fromarray(data).save(OUT / (name + ".png"), optimize=True)


def make_surfaces():
    coarse, middle, micro = field(6), field(21), field(96)
    pits = normalized((micro-.70)*3.3) * normalized((middle-.26)*2)
    aggregate = .22 + coarse*.23 + middle*.33 + micro*.27 - pits*.20
    paint = .38 + coarse*.40 + middle*.20 + pits*.10
    warped = Y + .020*np.sin(TAU*X*3) + .012*(coarse-.5)
    grain = np.sin(TAU*(warped*18 + middle*.31))
    growth = np.sin(TAU*(warped*47 + coarse*.47))
    timber = .48 + grain*.14 + growth*.085 + micro*.16 + coarse*.12
    foliage = .17 + coarse*.35 + middle*.38 + micro*.22
    pack("scenery", aggregate, paint, timber, foliage)


def make_ground():
    low, medium, kernels = field(5), field(17), field(117)
    stones = normalized((kernels-.66)*4.5) * normalized((medium-.26)*2.1)
    asphalt = .34 + low*.21 + kernels*.26 + stones*.19
    meadow = .18 + low*.32 + medium*.32 + kernels*.22
    rock = .29 + low*.26 + medium*.21 + np.sin(TAU*(Y*8 + X*3 + low*.36))*.11
    ripple = np.sin(TAU*(Y*9 + X*4 + medium*.28))
    sand = .40 + ripple*.13 + medium*.18 + kernels*.12
    pack("terrain", asphalt, meadow, rock, sand)


def make_actor_detail():
    low, flecks = field(8), field(117)
    weave = (np.cos(TAU*X*87)*np.cos(TAU*Y*87))*.14 + flecks*.35 + low*.18 + .24
    rubber = .29 + low*.24 + flecks*.31
    brush = .38 + .13*np.sin(TAU*(Y*92+low*.22)) + low*.21 + flecks*.13
    pebble = .30 + flecks*.36 + low*.16
    pack("materials", weave, rubber, brush, pebble)
    pack("roughness", .65+.34*weave, .73+.26*rubber, .50+.47*brush, .68+.29*pebble)


def make_plates():
    height, width = 64, 224
    atlas = Image.new("RGB", (width*4, height*4), "#edf1e8")
    font = ImageFont.load_default(size=37)
    caption = ImageFont.load_default(size=10)
    draw = ImageDraw.Draw(atlas)
    for index in range(16):
        x, y = width*(index % 4), height*(index//4)
        patrol = index == 15
        tint = "#d8dcba" if patrol else "#f6edd0"
        draw.rounded_rectangle((x+1, y+1, x+width-2, y+height-2), 8, fill=tint, outline="#283947", width=2)
        draw.text((x+width/2, y+4), "TASK FORCE" if patrol else "METROPOLI", fill="#346475", font=caption, anchor="mt")
        plate = "TF  04" if patrol else f"MP  {(index*37 + 241) % 1000:03d}"
        draw.text((x+width/2,y+39),plate,fill="#293845",font=font,anchor="mm",stroke_width=1)
        for bolt in (12,width-13):
            draw.ellipse((x+bolt-2,y+7,x+bolt+2,y+11),fill="#78888a")
        draw.rectangle((x+width-23,y+height-15,x+width-10,y+height-8),fill="#d49642")
    atlas.save(OUT / "registrations.png", optimize=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    make_surfaces()
    make_ground()
    make_actor_detail()
    make_plates()
