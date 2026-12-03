"""Generate one watertight skin from smoothly blended implicit volumes."""
from pathlib import Path
import sys
import numpy as np
from skimage.measure import marching_cubes

STEP = np.float32(.009)
ORIGIN = np.array([-.62, -.36, -.05], dtype=np.float32)
MAXIMUM = np.array([.62, .37, 1.77], dtype=np.float32)
x, y, z = np.ogrid[tuple(slice(0,int(n)) for n in np.ceil((MAXIMUM-ORIGIN)/STEP))]
x, y, z = [axis.astype(np.float32)*STEP+o for axis,o in zip((x,y,z),ORIGIN)]

from character_volumes import character_regions, merge, smoothstep

trunk, arms, legs, head = character_regions(x, y, z, player="--player" in sys.argv[2:])
for leg in legs:
    trunk = merge(trunk, leg, .094)
# A broad shoulder transition is useful high on the chest. Applying it under
# the elbow would turn the resting arm and flank into a continuous web.
shoulder_blend = .024+.070*smoothstep(.98,1.11,z)
for arm in arms:
    trunk = merge(trunk, arm, shoulder_blend)
field = merge(trunk, head, .055)
vertices,faces,_,_=marching_cubes(field,level=0,spacing=(STEP,)*3,allow_degenerate=False)
vertices+=ORIGIN
out=Path(sys.argv[1])
# OBJ is intentionally a transient interchange. The editable .blend is the ship source.
with out.open("w") as stream:
    for x0,y0,z0 in vertices:
        stream.write(f"v {x0:.7f} {y0:.7f} {z0:.7f}\n")
    for a,b,c in faces+1:
        stream.write(f"f {a} {b} {c}\n")
