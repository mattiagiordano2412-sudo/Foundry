"""Prepare the original ImageGen diffuse quadrants for repeatable Godot sampling."""
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ATLAS = Image.open(ROOT / "tools/blender/sources/forest_material_atlas.jpg").convert("RGB")
OUT = ROOT / "assets/environment/forest_town"
HALF = ATLAS.width//2
TILE = 512
BAND = 56


def make_repeat(values, axis):
    values = np.swapaxes(values, 0, axis).copy()
    correction = (values[-1]-values[0])*.5
    for i in range(BAND):
        weight = .5+.5*np.cos(np.pi*i/(BAND-1))
        values[i] += correction*weight
        values[-(i+1)] -= correction*weight
    return np.swapaxes(values, 0, axis)


def save(name, column, row, strength):
    x, y = column*HALF, row*HALF
    image = ATLAS.crop((x+10,y+10,x+HALF-10,y+HALF-10))
    image = image.resize((TILE,TILE),Image.Resampling.LANCZOS)
    values = np.asarray(image).astype(float)
    values = make_repeat(make_repeat(values,0),1)
    luma = values @ np.array([.2126,.7152,.0722])
    if name == "wood":
        # Keep each Blender timber material's hue and multiply by the grain only.
        values = 225+np.repeat((luma-luma.mean())[:,:,None],3,axis=2)*strength
    else:
        values = values.mean(axis=(0,1))+(values-values.mean(axis=(0,1)))*strength
    Image.fromarray(np.uint8(np.clip(values,0,255))).save(OUT / (name+".png"))


for spec in (("asphalt",0,0,1.10),("wood",1,0,1.32),("trail",0,1,.77),("grass",1,1,.64)):
    save(*spec)
