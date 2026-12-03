"""Make the reference and in-engine comparison boards from studio captures."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[2]
NAMES = (
    "Pickup", "Fuoristrada", "Station wagon", "SUV familiare", "Furgone da lavoro",
    "Utilitaria anni ’90", "Compatta", "Berlina usata", "Lowrider", "Muscle car",
    "Coupé sportiva", "Taxi", "Furgoncino", "Monovolume",
)
PAPER = "#c5d2df"
INK = "#263742"


def font(px):
    preferred = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")
    return ImageFont.truetype(str(preferred),px) if preferred.exists() else ImageFont.load_default(size=px)


def tile(canvas,image,origin,width,height):
    image = ImageOps.contain(image.convert("RGB"),(width,height),Image.Resampling.LANCZOS)
    x,y = origin
    canvas.paste(image,(x+(width-image.width)//2,y+(height-image.height)//2))


def cars(ref,before,after,output):
    width,height,margin,gap = 272,184,106,5
    result = Image.new("RGB",(margin+width*7+gap,(height*3+45)*2+gap),PAPER)
    pen = ImageDraw.Draw(result)
    for index,name in enumerate(NAMES):
        group,column = divmod(index,7)
        x,y = margin+column*width,gap+group*(height*3+45)
        pen.text((x+10,y+8),f"{index+1:02d}   {name}",font=font(19),fill=INK)
        left,right = [round(ref.width/7*v) for v in (column,column+1)]
        top,bottom = [round(ref.height/2*v) for v in (group+.125,group+.88)]
        images = [ref.crop((left+4,top,right-4,bottom)),
                  Image.open(before/f"{index+1:02d}-front.png"),
                  Image.open(after/f"{index+1:02d}-front.png")]
        for row,image in enumerate(images):
            tile(result,image,(x+gap,y+41+row*height),width-gap,height-gap)
        if column==0:
            for row,label in enumerate(("Reference","Prima","Dopo")):
                pen.text((12,y+112+row*height),label,font=font(16),fill=INK)
    result.save(output/"confronto-14-auto.jpg",quality=92,optimize=True)


def bike(ref,before,after,output):
    width,height,margin = 570,322,118
    result = Image.new("RGB",(width*2+margin,3*height+43),PAPER)
    pen = ImageDraw.Draw(result)
    for i,angle in enumerate(("side","front")):
        x = i*width+margin
        pen.text((x+14,11),"Profilo" if i==0 else "Tre quarti",font=font(22),fill=INK)
        cut = round(ref.width*.591)
        source = ref.crop((0,0,cut,ref.height)) if i==0 else ref.crop((cut,0,ref.width,ref.height))
        for row,image in enumerate((source,Image.open(before/f"15-{angle}.png"),Image.open(after/f"15-{angle}.png"))):
            tile(result,image,(x,40+row*height),width-6,height-6)
            if i==0:
                pen.text((14,186+row*height),("Reference","Prima","Dopo")[row],font=font(18),fill=INK)
    result.save(output/"confronto-scrambler.jpg",quality=93,optimize=True)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("--out",type=Path,default=ROOT/"docs/previews/vehicles")
    parser.add_argument("--cars-only",action="store_true")
    args = parser.parse_args()
    args.out.mkdir(parents=True,exist_ok=True)
    reference = ROOT/"docs/previews/vehicles"
    cars(Image.open(reference/"reference-auto.png"),args.before,args.after,args.out)
    if not args.cars_only:
        bike(Image.open(reference/"reference-scrambler.png"),args.before,args.after,args.out)
