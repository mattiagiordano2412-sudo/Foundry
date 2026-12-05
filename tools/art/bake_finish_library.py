"""Pack an ImageGen 2x2 albedo sheet into a periodic game data atlas.
RG stores a synthesized tangent gradient, B pigment modulation, A roughness.
No baked directional lighting, no per-instance texture, no new draw call.
Usage: python tools/art/bake_finish_library.py source.png atlas.png
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image, ImageFilter

def seam(a, size=28):
    a=a.copy()
    for ax in (0,1):
        a=np.swapaxes(a,0,ax)
        for k in range(size):
            w=.5*(1+np.cos(np.pi*k/size))
            middle=(a[k]+a[-1-k])*.5
            first=a[k].copy()
            a[k]=first*(1-w)+middle*w
            a[-1-k]=a[-1-k]*(1-w)+middle*w
        a=np.swapaxes(a,0,ax)
    return a

def bake(source:Path,out:Path):
    image=Image.open(source).convert('RGB')
    w,h=image.size
    atlas=np.empty((512,512,4),dtype=np.uint8)
    for i,roughness in enumerate((.83,.88,.70,.47)):
        ox=i%2; oy=i//2
        crop=image.crop((ox*w//2+12,oy*h//2+12,(ox+1)*w//2-12,(oy+1)*h//2-12))
        sample=crop.resize((224,224),Image.Resampling.LANCZOS).convert('L')
        luminosity=np.asarray(sample,dtype=np.float32)/255
        lo,hi=np.percentile(luminosity,[3,97])
        rho=seam(np.clip((luminosity-lo)/max(.035,hi-lo),0,1))
        relief=seam(np.asarray(Image.fromarray(np.uint8(rho*255)).filter(ImageFilter.GaussianBlur(1.40)),dtype=np.float32)/255)
        dx=(np.roll(relief,-1,1)-np.roll(relief,1,1))*.5
        dy=(np.roll(relief,-1,0)-np.roll(relief,1,0))*.5
        gain=(2.65,3.8,2.4,1.9)[i]
        rgba=np.stack((.5+np.clip(dx*gain,-.43,.43),
                       .5+np.clip(dy*gain,-.43,.43),
                       .50+(rho-.50)*.83,
                       roughness+(rho-.50)*.13),axis=-1)
        tile=np.uint8(np.clip(rgba,0,1)*255+.5)
        atlas[oy*256:(oy+1)*256,ox*256:(ox+1)*256]=np.pad(tile,((16,16),(16,16),(0,0)),mode='wrap')
    Image.fromarray(atlas).save(out,optimize=True)
if __name__=='__main__':
    bake(Path(sys.argv[1]),Path(sys.argv[2]))
