"""Compare the noses of all fourteen cars on one Godot review sheet."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw

from compose_vehicle_review import NAMES, ROOT, font, tile

# Bounds in each original cell. The crop carries the hood, lenses and bumper
# from the same reference view without trying to reconstruct its camera.
CUTS = (
    (.015,.398,.596,.795), (.030,.379,.651,.823), (.021,.472,.631,.772),
    (.026,.353,.631,.817), (.023,.421,.613,.825), (.036,.458,.676,.821),
    (.075,.412,.647,.822), (.005,.448,.655,.828), (.010,.448,.697,.793),
    (.021,.442,.701,.798), (.046,.444,.716,.815), (.028,.427,.706,.826),
    (.047,.416,.678,.830), (.026,.406,.690,.833),
)


def compose(before,after,output):
    reference = Image.open(ROOT/"docs/previews/vehicles/reference-auto.png").convert("RGB")
    column_width,row_height,margin,header = 278,173,172,46
    sheet = Image.new("RGB",(margin+column_width*4,header+row_height*14+6),"#d0dbe4")
    pen = ImageDraw.Draw(sheet)
    headings = ("Reference · dettaglio","Prima · tre quarti","Dopo · tre quarti","Dopo · frontale")
    for j,title in enumerate(headings):
        pen.text((margin+column_width*j+10,12),title,font=font(19),fill="#203c4a")
    for i,name in enumerate(NAMES):
        group,column = divmod(i,7)
        x0,y0,x1,y1 = CUTS[i]
        rect = (round(reference.width/7*(column+x0)),round(reference.height/2*(group+y0)),
                round(reference.width/7*(column+x1)),round(reference.height/2*(group+y1)))
        n = f"{i+1:02d}"
        y = header+row_height*i
        pen.text((16,y+57),n,font=font(17),fill="#28414c")
        pen.text((16,y+81),name,font=font(17),fill="#28414c")
        images = (reference.crop(rect),Image.open(before/f"{n}-nose-quarter.png"),
                  Image.open(after/f"{n}-nose-quarter.png"),Image.open(after/f"{n}-nose-head.png"))
        for j,image in enumerate(images):
            tile(sheet,image,(margin+j*column_width,y),column_width-7,row_height-7)
    output.parent.mkdir(parents=True,exist_ok=True)
    sheet.save(output,quality=94,optimize=True)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    args = parser.parse_args()
    compose(args.before,args.after,args.output)
