"""Combine the three Godot validation views for each move into contact sheets."""
from argparse import ArgumentParser
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

parser=ArgumentParser()
parser.add_argument("frames",type=Path)
parser.add_argument("output",type=Path)
args=parser.parse_args()
root=Path(__file__).resolve().parents[2]
attacks=json.loads((root/"assets/combat/catalog.json").read_text())["attacks"]
font=ImageFont.load_default(size=17)
args.output.mkdir(parents=True,exist_ok=True)
for mode in ("unarmed","claw"):
    names=[name for name,info in attacks.items() if info["mode"]==mode]
    for page in range(2):
        image=Image.new("RGB",(855,1037),"#14232d")
        draw=ImageDraw.Draw(image)
        draw.text((10,13),f"{mode.upper()} · Preparazione (fronte)   /   Contatto (lato)   /   Follow-through (tre quarti)",
                  fill="#f3d09e",font=font)
        for row,name in enumerate(names[page*6:page*6+6]):
            top=42+row*165
            draw.text((10,top),name,fill="#eaf3f8",font=font)
            for column,key in enumerate(("fronte","lato","tre-quarti")):
                with Image.open(args.frames/f"{name}-{key}.jpg") as frame:
                    crop=frame.crop((145,8,495,350))
                    crop.thumbnail((278,142))
                    left=int(10+column*280+(270-crop.width)/2)
                    image.paste(crop,(left,top+22))
        image.save(args.output/f"combat-{mode}-{page+1}.jpg",quality=92,optimize=True)
