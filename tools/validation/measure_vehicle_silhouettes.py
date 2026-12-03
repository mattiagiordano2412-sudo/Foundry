"""Measure projected silhouette proportions using the concept and two Godot captures."""

import argparse
import csv
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from compose_vehicle_review import NAMES, ROOT, font


def solid_subject(mask):
    connected = ndimage.binary_closing(mask,iterations=3)
    labels,_ = ndimage.label(connected)
    sizes = np.bincount(labels.flatten())
    sizes[0] = 0
    return ndimage.binary_fill_holes(labels==sizes.argmax())


def concept_subject(rgb):
    image = rgb.astype(float)/255
    bright = image.mean(axis=2)
    chroma = image/np.maximum(image.sum(axis=2,keepdims=True),.01)
    background = np.median(chroma[3:24,13:-13].reshape(-1,3),axis=0)
    # Work in chromaticity first so the soft blue ground shadow stays outside
    # the contour. Very dark pixels preserve the tires and grille.
    distance = np.linalg.norm(chroma-background,axis=2)
    level = np.median(bright[3:24,13:-13])
    return solid_subject((distance>.034)|((bright<level*.77)&(distance>.017))|(bright>.89))


def studio_subject(image):
    rgb = np.asarray(image.convert('RGB')).astype(int)
    return solid_subject((rgb[:,:,0]-rgb[:,:,1]<100)|(rgb[:,:,2]-rgb[:,:,1]<94))


def extent(mask):
    y,x = np.nonzero(mask)
    return int(x.min()),int(y.min()),int(x.max()+1),int(y.max()+1)


def measurements(mask):
    left,top,right,bottom = extent(mask)
    # Horizontal mass sampled in the upper half, normalized to the whole
    # silhouette, tracks the stance of the cabin against the lower body.
    width,height = right-left,bottom-top
    upper_width = np.count_nonzero(mask[top+round(.31*height)])
    return height/width,upper_width/width


def concept_inputs(root):
    ref = Image.open(root/"reference-auto.png").convert("RGB")
    for index,name in enumerate(NAMES):
        group,column = divmod(index,7)
        left,right = [round(ref.width/7*v) for v in (column,column+1)]
        top,bottom = [round(ref.height/2*v) for v in (group,group+1)]
        yield index+1,name,"front",ref.crop((left+7,top+7,right-7,bottom-7))
    bike = Image.open(root/"reference-scrambler.png").convert("RGB")
    split = round(.591*bike.width)
    yield 15,"Scrambler","front",bike.crop((split,0,bike.width,bike.height))
    yield 15,"Scrambler","side",bike.crop((0,0,split,bike.height))


def silhouette_board(rows,output):
    width,height,gap,label = 220,190,8,105
    sheet = Image.new("RGB",(label+7*width+gap,2*(3*height+43)),"#e0e8ed")
    pen = ImageDraw.Draw(sheet)
    for index,(name,masks) in enumerate(rows):
        group,column = divmod(index,7)
        x,y = label+column*width,group*(3*height+43)
        pen.text((x+10,y+11),name,font=font(18),fill="#243745")
        for stage,mask in enumerate(masks):
            foreground = Image.fromarray(np.uint8(mask)*255).crop(extent(mask))
            target = 186
            shape_height = round(target*foreground.height/foreground.width)
            foreground = foreground.resize((target,shape_height),Image.Resampling.LANCZOS)
            left = x+(width-target)//2
            top = y+36+stage*height+(height-shape_height)//2
            sheet.paste("#202b33",(left,top,left+target,top+shape_height),foreground)
            if column==0:
                pen.text((12,y+36+stage*height+height//2),("Reference","Prima","Dopo")[stage],
                         font=font(16),fill="#243745")
    sheet.save(output,quality=92,optimize=True)


def audit(before,after,output,annotated,cars_only=False,silhouettes=None):
    labels = ('vehicle','view','ref_h_w','before_h_w','after_h_w','ref_upper_width',
              'before_upper_width','after_upper_width')
    values = []
    figures = []
    for index,name,angle,reference in concept_inputs(ROOT/"docs/previews/vehicles"):
        if cars_only and index>14:
            break
        concept = concept_subject(np.asarray(reference))
        old = studio_subject(Image.open(before/f"{index:02d}-{angle}-mask.png"))
        current = studio_subject(Image.open(after/f"{index:02d}-{angle}-mask.png"))
        shapes = (concept,old,current)
        measures = np.array([measurements(shape) for shape in shapes])
        if silhouettes and index<=14:
            figures.append((name,shapes))
        values.append([name,angle,*[f'{x:.3f}' for x in measures.T.flatten()]])
        if annotated:
            ink = ImageDraw.Draw(reference)
            ink.rectangle(extent(concept),outline="#d8224a",width=3)
            reference.save(annotated/f"{index:02d}-{angle}.jpg")
    with output.open('w',newline='',encoding='utf-8') as file:
        writer = csv.writer(file,lineterminator="\n")
        writer.writerow(labels)
        writer.writerows(values)
    if silhouettes:
        silhouette_board(figures,silhouettes)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--annotated",type=Path)
    parser.add_argument("--cars-only",action="store_true")
    parser.add_argument("--silhouettes",type=Path)
    args = parser.parse_args()
    if args.annotated:
        args.annotated.mkdir(parents=True,exist_ok=True)
    audit(args.before,args.after,args.output,args.annotated,args.cars_only,args.silhouettes)
