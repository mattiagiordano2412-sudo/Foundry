"""Produce a close-up and a front/profile check for every car's front glazing."""

import argparse
import csv
import json
from pathlib import Path

from PIL import Image, ImageDraw

from compose_vehicle_review import NAMES, ROOT, font, tile

IDS = ("work_pickup", "short_4x4", "station_wagon", "family_suv", "work_van",
       "nineties_hatch", "city_compact", "used_sedan", "lowrider", "muscle",
       "sport_coupe", "taxi", "delivery_van", "minivan")

# Editorial cuts in the original photographs, keeping the scuttle, roof
# header and A-pillars in frame. No perspective correction is applied.
CUTS = (
    (.24,.259,.72,.522), (.278,.225,.755,.49), (.220,.301,.795,.559),
    (.215,.216,.785,.515), (.135,.246,.703,.570), (.230,.305,.791,.568),
    (.165,.230,.808,.581), (.220,.250,.796,.555), (.309,.292,.784,.531),
    (.233,.269,.793,.537), (.245,.286,.795,.574), (.228,.257,.813,.561),
    (.125,.214,.725,.576), (.071,.200,.766,.631),
)


def reference_cut(sheet,index):
    row,column = divmod(index,7)
    x0,y0,x1,y1 = CUTS[index]
    rect = (round(sheet.width/7*(column+x0)),round(sheet.height/2*(row+y0)),
            round(sheet.width/7*(column+x1)),round(sheet.height/2*(row+y1)))
    return sheet.crop(rect)


def board(before,after,output,side_check):
    reference = Image.open(ROOT/"docs/previews/vehicles/reference-auto.png").convert("RGB")
    width, height, left, top = 282, 181, 178, 51
    stages = ("Prima · frontale","Dopo · frontale","Prima · profilo","Dopo · profilo") if side_check else (
        "Reference · dettaglio","Prima · tre quarti","Dopo · tre quarti","Dopo · profilo")
    canvas = Image.new("RGB",(left+len(stages)*width+10,top+14*height+9),"#d0dbe4")
    pen = ImageDraw.Draw(canvas)
    for i,stage in enumerate(stages):
        pen.text((left+width*i+12,13),stage,font=font(19),fill="#203c4a")
    for idx,name in enumerate(NAMES):
        y = top+idx*height
        number = f"{idx+1:02d}"
        pen.text((15,y+64),number,font=font(17),fill="#28414c")
        pen.text((15,y+87),name,font=font(17),fill="#28414c")
        if side_check:
            images = tuple(Image.open(folder/f"{number}-glass-{angle}.png")
                           for angle in ("head","profile") for folder in (before,after))
        else:
            images = (reference_cut(reference,idx),Image.open(before/f"{number}-glass-quarter.png"),
                      Image.open(after/f"{number}-glass-quarter.png"),Image.open(after/f"{number}-glass-profile.png"))
        for j,image in enumerate(images):
            tile(canvas,image,(left+j*width,y),width-6,height-6)
    canvas.save(output,quality=94,optimize=True)


def angles(before,after,output):
    earlier = json.loads((before/"glass.json").read_text())
    later = json.loads((after/"glass.json").read_text())
    with output.open("w",encoding="utf-8",newline="") as file:
        csv_output = csv.writer(file,lineterminator="\n")
        csv_output.writerow(("auto","prima_gradi_dalla_verticale","dopo_gradi_dalla_verticale",
                             "prima_altezza_vetro_m","dopo_altezza_vetro_m"))
        for key,name in zip(IDS,NAMES):
            csv_output.writerow((name,*[f"{version[key][field]:.3f}" for field in ("rake","height")
                                       for version in (earlier,later)]))


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    board(args.before,args.after,args.output/"parabrezza.jpg",False)
    board(args.before,args.after,args.output/"frontali-e-profili.jpg",True)
    angles(args.before,args.after,args.output/"inclinazioni.csv")
