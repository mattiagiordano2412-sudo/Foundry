"""Bake seam-free reference-style cumulus volumes into the free-roam sky.
No city silhouette or sun is baked: island geometry and directional sunlight
remain the only skyline and sun. Clock phases share cloud shapes.
"""
from pathlib import Path
import numpy as np
from PIL import Image
W,H=1536,768
ROOT=Path(__file__).resolve().parents[2]/'assets/environment/art_sky'
ROOT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(21658)
u=(np.arange(W,dtype='float32')+.5)/W;v=(np.arange(H,dtype='float32')+.5)/H
phi=(u-.5)*np.pi*2; theta=(.5-v)*np.pi
dx=np.sin(phi)[None,:]*np.cos(theta)[:,None]
dz=-np.cos(phi)[None,:]*np.cos(theta)[:,None]
dy=np.sin(theta)[:,None]+dx*0
ray=np.stack([dx,dy,dz],axis=-1).astype('float32')
def rgb(s):return np.array([int(s[i:i+2],16)/255 for i in [0,2,4]],dtype='float32')
def ease(a,b,x):
 f=np.clip((x-a)/(b-a),0.,1.);return f*f*(3-2*f)
def blend(a,b,t):return a*(1-t[...,None])+b*t[...,None]
def direction(angle,elevation):return np.array([np.sin(angle)*np.cos(elevation),np.sin(elevation),-np.cos(angle)*np.cos(elevation)],dtype='float32')
profiles={
 'day':('286cbd','55a5e3','abdbee','929ec7','fff3df',1.50,.65),
 'dawn':('4781c6','80addf','f5bc99','a599c4','fff0c9',-.85,.29),
 'dusk':('404888','7c82c2','f1a993','8d79ab','ffc9ab',1.60,.31),
 'night':('1b1e54','424085','7b6796','514575','a291b7',.90,.43),
 'storm':('4a5a81','586e99','9eb7c9','3e486b','899ac0',-.50,.48),
}
banks=[
 (-2.96,.29,.26,.115),(-2.44,.50,.23,.139),(-2.09,.21,.33,.173),(-1.51,.74,.27,.198),
 (-1.18,.22,.21,.125),(-.74,.44,.28,.164),(-.28,.17,.22,.105),(.22,.31,.355,.193),
 (.79,.58,.28,.19),(1.10,.23,.19,.108),(1.54,.41,.27,.148),(2.07,.20,.30,.15),
 (2.43,.68,.34,.235),(2.90,.34,.23,.125),(-2.20,1.08,.40,.19),
 (.42,1.16,.41,.27),(2.05,1.22,.31,.179),(-.87,.94,.33,.16)]
storm_extra=[(-2.85,.56,.45,.245),(-2.31,.69,.43,.27),(-1.83,.47,.45,.26),(-1.27,.64,.50,.29),
             (-.65,.53,.42,.25),(-.1,.64,.35,.245),(2.76,.66,.48,.26),(.67,.84,.30,.24)]
# A central hull and a collection of rounded, partially occluding lobes.
def lobes(w,h):
 rs=[]
 for x,y,rx,ry,z,r in [
  (-.20,-.26,.66,.32,-.12,.42),(.26,-.21,.66,.31,-.10,.49),
  (-.59,-.14,.36,.32,.11,.34),(.57,-.12,.39,.39,.05,.35),
  (-.29,.135,.45,.52,.06,.47),(.10,.31,.425,.56,-.02,.52),
  (.37,.155,.39,.46,.165,.49),(-.02,-.09,.57,.37,.295,.60),
  (.46,-.20,.43,.31,.305,.44),(-.42,-.22,.44,.27,.26,.38),
 ]:
  rs.append((w*(x+rng.uniform(-.043,.043)),h*(y+rng.uniform(-.06,.06)),
             w*rx*rng.uniform(.91,1.10),h*ry*rng.uniform(.94,1.12),z,r))
 return rs
shapes=[(*g,lobes(g[2],g[3])) for g in banks]
extra=[(*g,lobes(g[2],g[3])) for g in storm_extra]
for phase,(zen,mid,horizon,shadow,lit,solar,elevation) in profiles.items():
 result=blend(rgb(mid),rgb(zen),ease(.05,.94,dy))
 result=blend(result,rgb(horizon),(.82*(1.-ease(-.02,.26,dy))))
 result=blend(result,rgb(horizon)*.79,ease(0.,.70,-dy))
 sun=direction(solar,elevation)
 for az,el,w,h,spheres in sorted(shapes+(extra if phase=='storm' else []),key=lambda q:q[2]):
  forward=direction(az,el); across=direction(az+np.pi/2,0.)
  up=np.cross(across,forward)
  face=ray@forward
  valid=np.flatnonzero((face>.77).ravel())
  r3=ray.reshape(-1,3)[valid]
  right=r3@across; vert=r3@up
  inside=(np.abs(right)<w*1.1)&(np.abs(vert)<h*1.1)
  valid=valid[inside];right=right[inside];vert=vert[inside]
  if not valid.size:continue
  dist=np.full(len(valid),-20,dtype='float32')
  alpha=np.zeros_like(dist); bound=np.zeros_like(dist); beam=np.zeros_like(dist)
  for ox,oy,rx,ry,z,rz in spheres:
   x=(right-ox)/rx; y=(vert-oy)/ry
   radial=x*x+y*y
   sphere=np.sqrt(np.clip(1.-radial,0.,1.))
   depth=z+rz*sphere
   present=radial<1.035
   mark=present&(depth>dist)
   normal_light=x*(sun@across)*.65+y*(sun@up)*.83+sphere*(-sun@forward*.30+.72)
   beam=np.where(mark,normal_light,beam)
   bound=np.where(mark,sphere,bound)
   dist=np.where(mark,depth,dist)
   alpha=np.maximum(alpha,1.-ease(.985,1.035,radial))
  grading=ease(-.10,.88,beam)*.62+ease(-.46,.60,vert/h)*.38
  grad=grading*.90+(.18-.18*bound)*ease(.31,.95,vert/h)
  cloud=blend(rgb(shadow),rgb(lit),np.clip(grad,0.,1.))
  if phase=='day':
   cloud+=np.array([.032,.021,.005],dtype='float32')*ease(.62,.95,grad)[...,None]
  flat=result.reshape(-1,3)
  flat[valid]=blend(flat[valid],cloud,alpha*(.90 if phase=='night' else .985))
 if phase=='night':
  stars=np.random.default_rng(121)
  for k in range(330):
   x=int(stars.integers(0,W));y=int(stars.integers(62,350))
   if result[y,x,0]<.35:result[y,x]+=stars.uniform(.06,.17)
 if phase=='storm':
  # Dark, directional curtain in one bank; retain bright visible opposite sky.
  facing=1.-ease(.12,.92,np.cos(phi-.42)[None,:])
  curtain=ease(.03,.25,dy)*(1.-ease(.33,.90,dy))*facing
  streak=np.sin(phi[None,:]*907.+dy*37.)*.5+.5
  result=blend(result,rgb('647a9c'),curtain*(.12+streak*.028))
 Image.fromarray(np.uint8(np.clip(result*255,0,255)),'RGB').save(ROOT/f'{phase}-cumulus58.jpg',quality=90,optimize=True)
