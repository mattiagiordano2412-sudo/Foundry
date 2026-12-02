"""Combine the Blender phase captures into compact review sheets."""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

parser=argparse.ArgumentParser()
parser.add_argument("frames",type=Path)
parser.add_argument("output",type=Path)
args=parser.parse_args()
args.output.mkdir(parents=True,exist_ok=True)
FONT=ImageFont.load_default(size=17)
GROUPS={
    "locomozione": ("idle_neutral","walk_cycle","walk_start","walk_stop","run_cycle","run_start","run_stop","pivot_180"),
    "salto": ("jump_takeoff","jump_airborne","jump_fall","jump_land_soft","jump_land_hard"),
    "combattimento": ("punch_left","punch_right","punch_heavy","claws_extend","claws_retract",
                       "claws_slash_left","claws_slash_diagonal","claws_double_slash","claws_thrust"),
    "reazioni": ("hit_react_right","ragdoll_transition","fall_front","fall_back","get_up_front","get_up_back"),
}
WIDTH,HEIGHT=220,245
for title,clips in GROUPS.items():
    images=Image.new("RGB",(4*WIDTH+30,(HEIGHT+27)*len(clips)+48), "#17232d")
    draw=ImageDraw.Draw(images)
    draw.text((14,13),title.upper()+"  ·  14% / 38% / 60% / 88%",font=FONT,fill="#f7d29a")
    for row,clip in enumerate(clips):
        y=46+row*(HEIGHT+27)
        draw.text((14,y),clip,font=FONT,fill="#eaf3f8")
        for col in range(4):
            path=args.frames/(clip+f"-{col+1}.png")
            with Image.open(path) as source:
                image=source.convert("RGB")
                image.thumbnail((WIDTH-8,HEIGHT))
                images.paste(image,(14+col*WIDTH,y+24))
    images.save(args.output/(title+".jpg"),quality=89,optimize=True)
