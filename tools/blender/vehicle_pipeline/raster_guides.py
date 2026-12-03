"""Rasterize matching UV and signed-edge PNGs and validate island occupancy."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

CANVAS = "#26303b"
ISLAND = "#a4a8a9"
OUTLINE = "#e4e6df"
EDGE_COLORS = {"convex":"#fff1c8","concave":"#ec514e"}


def face_mask(faces, res, validate):
    coverage = np.zeros((res,res),np.uint16)
    for face in faces:
        uv = np.array(face)
        if np.any(uv < 0) or np.any(uv > 1):
            raise ValueError("An island extends beyond UV 0–1")
        xy = (uv*np.array([1,-1])+[0,1])*(res-1)
        x,y = np.floor(xy.min(axis=0)).astype(int)
        high = np.ceil(xy.max(axis=0)).astype(int)
        tile = Image.new("L",tuple(high-[x,y]+1))
        ImageDraw.Draw(tile).polygon([tuple(p-[x,y]) for p in xy],fill=1)
        inside = np.asarray(tile)
        if validate:
            tile = tile.filter(ImageFilter.MinFilter(3))
            inside = np.asarray(tile)
        coverage[y:high[1]+1,x:high[0]+1] += inside
    if validate and np.any(coverage>1):
        raise ValueError(f"UV overlap detected on {np.count_nonzero(coverage>1)} pixels")
    return coverage>0


def export(asset, res):
    face_mask(asset["faces"],res,True)
    factor = 2
    size = res*factor
    def to_px(v):
        return v[0]*(size-1), (1.0-v[1])*(size-1)
    layout = Image.new("RGB",(size,size),CANVAS)
    edge = layout.copy()
    for image in (layout,edge):
        draw = ImageDraw.Draw(image)
        for face in asset["faces"]:
            draw.polygon([to_px(p) for p in face],fill=ISLAND)
    lines = ImageDraw.Draw(layout)
    for face in asset["faces"]:
        path = [to_px(p) for p in face]
        lines.line(path+[path[0]],fill=OUTLINE,width=factor)
    lines = ImageDraw.Draw(edge)
    for a,b,kind in asset["edges"]:
        lines.line([to_px(a),to_px(b)],fill=EDGE_COLORS[kind],width=factor*2)
    return (layout.resize((res,res),Image.Resampling.LANCZOS),edge.resize((res,res),Image.Resampling.LANCZOS))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("geometry",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--resolution",type=int,default=512)
    args = parser.parse_args()
    source = json.loads(args.geometry.read_text())
    args.output.mkdir(parents=True,exist_ok=True)
    pairs = {}
    for name, asset in source['assets'].items():
        pairs[name] = export(asset,args.resolution)
        for suffix, image in zip(("uv","edges"),pairs[name]):
            image.save(args.output / f"{name}_{suffix}.png",optimize=True)
    dimension = args.resolution
    for group, names in source['groups'].items():
        for channel,suffix in enumerate(("uv","edges")):
            atlas = Image.new("RGB",(dimension*2,dimension*2),CANVAS)
            for i,name in enumerate(names):
                atlas.paste(pairs[name][channel],(i%2*dimension,i//2*dimension))
            atlas.save(args.output / f"{group}_batch_{suffix}.png",optimize=True)


if __name__ == '__main__':
    main()
