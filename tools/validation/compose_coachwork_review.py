"""Build an in-Godot bodywork review with paired views for each car."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

from compose_vehicle_review import INK, NAMES, PAPER, font, tile


VIEWS = (
    ("head","Davanti"), ("back","Dietro"), ("left","Profilo sinistro"),
    ("right","Profilo destro"), ("top","Dall’alto"), ("bottom","Da sotto"),
    ("front","Tre quarti anteriore sinistro"), ("front-right","Tre quarti anteriore destro"),
    ("rear","Tre quarti posteriore destro"), ("rear-right","Tre quarti posteriore sinistro"),
    ("steer-left","A fine sterzo a sinistra"), ("steer-right","A fine sterzo a destra"),
)


def compose(before, after, output):
    cell_w,cell_h = 514,352
    paper = (cell_w*4,cell_h*((len(VIEWS)+1)//2)+55)
    pages = []
    for index,name in enumerate(NAMES,1):
        page = Image.new("RGB",paper,PAPER)
        ink = ImageDraw.Draw(page)
        ink.text((18,10),f"{index:02} · {name}",font=font(31),fill=INK)
        for i,(angle,label) in enumerate(VIEWS):
            row,column = divmod(i,2)
            x,y = column*cell_w*2,53+row*cell_h
            for j,(version,folder) in enumerate((("Prima",before),("Dopo",after))):
                offset = x+j*cell_w
                ink.text((offset+12,y+4),f"{label} · {version}",font=font(20),fill=INK)
                with Image.open(folder/f"{index:02}-{angle}.png") as image:
                    tile(page,image,(offset+4,y+32),cell_w-8,cell_h-35)
        pages.append(page)
    output.parent.mkdir(exist_ok=True,parents=True)
    pages[0].save(output,save_all=True,append_images=pages[1:],resolution=150)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    args = parser.parse_args()
    compose(args.before,args.after,args.output)
