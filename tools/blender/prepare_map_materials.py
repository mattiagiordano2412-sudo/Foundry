"""Cut the ImageGen atlases into game albedos and make the repeat borders continuous."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance, ImageOps

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / 'tools/blender/sources'
TARGET = ROOT / 'assets/environment/map_materials'


def aligned_crop(image, align):
    rgb = np.asarray(image).astype(np.float32)
    width, height = image.size
    box = [5, 5, width-5, height-5]
    for axis in align:
        data = rgb if axis == 1 else rgb.transpose(1,0,2)
        size = len(data)
        offset, end = min(((i,j) for i in range(5,size//9+5,2)
                           for j in range(size-size//9-5,size-8,2)),
                          key=lambda pair: np.square(data[pair[0]:pair[0]+5]-data[pair[1]:pair[1]+5]).mean()
                          +(pair[0]+size-pair[1])*.45)
        box[axis], box[axis+2] = offset, end
    return image.crop(box)


def seamless(image, overlap):
    data = np.asarray(image).astype(np.float32)
    for axis in range(2):
        data = np.swapaxes(data,0,axis)
        width = data.shape[0]
        weight = (0.5+.5*np.cos(np.linspace(0,np.pi,2*overlap,endpoint=False)))[:,None,None]
        blend = data[-2*overlap:]*weight + data[:2*overlap]*(1-weight)
        data = np.concatenate((blend[overlap:],data[2*overlap:width-2*overlap],blend[:overlap]))
        data = np.swapaxes(data,0,axis)
    return Image.fromarray(np.uint8(np.clip(data,0,255)))


def prepare(source, columns, entries):
    atlas = Image.open(SOURCES / source).convert('RGB')
    w, h = atlas.size
    for n, (name, seam, tone) in enumerate(entries):
        x,y = n%columns,n//columns
        image = atlas.crop((round(x*w/columns),round(y*h/columns),
                            round((x+1)*w/columns),round((y+1)*h/columns)))
        if seam is not None:
            image = seamless(aligned_crop(image,seam),6 if seam else 22)
        else:
            image = image.crop((5,5,image.width-5,image.height-5))
        if name in ('sign_mercato','sign_forno'):
            image = image.crop((0,int(image.height*.15),image.width,int(image.height*.57)))
        if tone:
            image = ImageEnhance.Brightness(ImageEnhance.Color(image).enhance(tone[0])).enhance(tone[1])
        if name == 'forest_ground':
            moss = ImageOps.colorize(ImageOps.grayscale(image),'#3b4e2f','#a8b470')
            image = Image.blend(moss,image,.24)
        target_size = (512,512) if name.startswith('mural_') else (512,192) if name.startswith('sign_') else (256,256)
        image.resize(target_size,Image.Resampling.LANCZOS).save(TARGET / (name+'.png'),optimize=True)


TARGET.mkdir(parents=True,exist_ok=True)
prepare('hood_surfaces_imagegen.png',3,[
    ('brick_terracotta',(0,1),(.89,.94)),('brick_sage',(0,1),(.87,.86)),('plaster',(),(.77,.94)),
    ('paving',(),(.52,1.00)),('asphalt',(),(.91,.83)),('asphalt_patch',(),(.80,.91)),
    ('court',(),(.88,.9)),('painted_metal',(),(.98,.84)),('brick_rose',(0,1),(.84,.89)),
])
prepare('pine_surfaces_imagegen.png',2,[
    ('cedar',(1,),(.79,.90)),('shingle',(0,1),(.79,.87)),
    ('forest_ground',(),(.79,.87)),('gravel',(),(.73,.97)),
])
prepare('hood_graphics_imagegen.png',2,[
    ('mural_heron',None,None),('mural_cat',None,None),('sign_mercato',None,None),('sign_forno',None,None),
])
