"""Rasterize the fleet guide sheets or register ImageGen paint to their UVs."""

from pathlib import Path
import json
import sys

import numpy as np
from PIL import Image, ImageOps

from raster_guides import CANVAS, export

ROOT = Path(__file__).resolve().parents[3]
SOURCES = ROOT/'tools/blender/sources/vehicles'
from colors import PAINT


def guides(mesh):
    for suffix,image in zip(('uv','edges'),export(mesh,256)):
        atlas = Image.new('RGB',(1024,1024),CANVAS)
        for index in range(15):
            atlas.paste(image,(index%4*256,index//4*256))
        atlas.save(SOURCES/f'fleet-{suffix}.png',optimize=True)


def grade(pixels,color,amount):
    array = np.asarray(pixels,dtype=np.float32)
    center = np.median(array,axis=(0,1))
    return Image.fromarray(np.uint8(np.clip((array-center)*amount+color,0,255)))


def prepare(names):
    output = SOURCES/'paint'
    output.mkdir(exist_ok=True)
    with Image.open(SOURCES/'fleet-enamel-imagegen.png') as raw:
        atlas = raw.convert('RGB')
        for i,name in enumerate(names):
            x,y = i%4,i//4
            tile = atlas.crop((round(x*atlas.width/4),round(y*atlas.height/4),
                               round((x+1)*atlas.width/4),round((y+1)*atlas.height/4)))
            # Keep within the central front island, well inside the bevel guide.
            w,h = tile.size
            art = tile.crop((round(w*.15),round(h*.215),round(w*.85),round(h*.425)))
            panel = Image.new('RGB',(256,256),PAINT[i])
            art = ImageOps.contain(grade(art,PAINT[i],.94),(183,64),Image.Resampling.LANCZOS)
            py,px = np.ogrid[:art.height,:art.width]
            distance = np.minimum(np.minimum(px,art.width-1-px),np.minimum(py,art.height-1-py))
            alpha = Image.fromarray(np.uint8(np.clip(distance/8,0,1)*255))
            panel.paste(art,((256-art.width)//2,round(256*.33-art.height/2)),alpha)
            panel.save(output/(name+'.png'),optimize=True)
            # Keep the body on the same pigment. All four edges fade to the
            # same midtone, so the repeating UVs do not introduce a seam.
            chip = tile.crop((round(w*.19),round(h*.242),round(w*.30),round(h*.39)))
            tone = np.array(PAINT[i],dtype=np.int16)
            body = grade(chip,tone,.31 if name=='scrambler' else .12)
            if name!='scrambler':
                pixels = np.asarray(body,dtype=np.int16)
                body = Image.fromarray(np.uint8(np.clip(pixels,tone-7,tone+7)))
            body = body.resize((96,96),Image.Resampling.LANCZOS)
            px,py = np.mgrid[:96,:96]
            margin = np.minimum(np.minimum(px,95-px),np.minimum(py,95-py))
            body_plate = Image.new('RGB',(96,96),PAINT[i])
            body_plate.paste(body,mask=Image.fromarray(np.uint8(np.clip(margin/13,0,1)*255)))
            body_plate.save(output/(name+'_body.png'),optimize=True)


if __name__ == '__main__':
    geometry = json.loads(Path(sys.argv[1]).read_text())
    if '--guides' in sys.argv:
        guides(geometry['mesh'])
    else:
        prepare(geometry['order'])
