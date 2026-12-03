"""Measure projected silhouette proportions using the concept and two Godot captures."""

import argparse
import csv
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from compose_vehicle_review import NAMES, ROOT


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


def audit(before,after,output,annotated):
    labels = ('vehicle','view','ref_h_w','before_h_w','after_h_w','ref_upper_width',
              'before_upper_width','after_upper_width')
    values = []
    for index,name,angle,reference in concept_inputs(ROOT/"docs/previews/vehicles"):
        concept = concept_subject(np.asarray(reference))
        old = studio_subject(Image.open(before/f"{index:02d}-{angle}-mask.png"))
        current = studio_subject(Image.open(after/f"{index:02d}-{angle}-mask.png"))
        measures = np.array([measurements(shape) for shape in (concept,old,current)])
        values.append([name,angle,*[f'{x:.3f}' for x in measures.T.flatten()]])
        if annotated:
            ink = ImageDraw.Draw(reference)
            ink.rectangle(extent(concept),outline="#d8224a",width=3)
            reference.save(annotated/f"{index:02d}-{angle}.jpg")
    with output.open('w',newline='',encoding='utf-8') as file:
        writer = csv.writer(file,lineterminator="\n")
        writer.writerow(labels)
        writer.writerows(values)


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before",type=Path)
    parser.add_argument("after",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--annotated",type=Path)
    args = parser.parse_args()
    if args.annotated:
        args.annotated.mkdir(parents=True,exist_ok=True)
    audit(args.before,args.after,args.output,args.annotated)
