"""Pack the four ImageGen base-color samples into a padded Godot atlas."""
from pathlib import Path
import sys
from PIL import Image

src=Image.open(sys.argv[1]).convert("RGB")
a=Image.new("RGB",(512,512))
for i in range(4):
    x,y=i%2,i//2
    cell=(src.width//2,src.height//2)
    crop=src.crop((x*cell[0]+34,y*cell[1]+34,(x+1)*cell[0]-34,(y+1)*cell[1]-34))
    patch=crop.resize((240,240),Image.Resampling.LANCZOS)
    px,py=x*256,y*256
    a.paste(patch,(px+8,py+8))
    # Edge replication protects filtered samples near a cell's gutter.
    for xx in range(px,px+256):
        sx=max(0,min(239,xx-px-8))
        a.paste(patch.crop((sx,0,sx+1,1)).resize((1,8)),(xx,py))
        sx=max(0,min(239,xx-px-8))
        a.paste(patch.crop((sx,239,sx+1,240)).resize((1,8)),(xx,py+248))
    a.paste(patch.crop((0,0,1,240)).resize((8,240)),(px,py+8))
    a.paste(patch.crop((239,0,240,240)).resize((8,240)),(px+248,py+8))
a.save(Path(sys.argv[2]),optimize=True)
