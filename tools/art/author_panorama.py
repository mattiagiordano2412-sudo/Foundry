"""Generate seamless, intentionally stylized spherical cloud panoramas."""
from pathlib import Path
from PIL import Image
import numpy as np
W,H=2048,1024
out=Path(__file__).resolve().parents[2]/'assets/environment/art_sky'
out.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(349)
U=(np.arange(W,dtype='float32')+.5)/W; V=(np.arange(H,dtype='float32')+.5)/H
phi=(U-.5)*np.pi*2; theta=(.5-V)*np.pi
dx=np.sin(phi)[None,:]*np.cos(theta)[:,None]
dz=-np.cos(phi)[None,:]*np.cos(theta)[:,None]
dy=np.sin(theta)[:,None]+dx*0
lateral_samples=np.linspace(-1,1,13)
def color(x):
 return np.array([int(x[2*i:2*i+2],16)/255 for i in range(3)],dtype='float32')
def ease(lo,hi,x):
 f=np.clip((x-lo)/(hi-lo),0.,1.);return f*f*(3.-2.*f)
def mix(a,b,x):
 return a*(1.-x[...,None])+b*x[...,None]
def vec(phi,theta):
 return np.array([np.sin(phi)*np.cos(theta),np.sin(theta),-np.cos(phi)*np.cos(theta)])
# Mixed low banks and discrete overhead cotton-cloud groups. Phase changes
# only light and color; a cloud cannot jump a half turn at sunset.
groups=[
 (-2.82,.33,.23,.137),(-2.30,.18,.31,.11),(-1.79,.66,.35,.174),(-1.34,.52,.24,.135),
 (-.85,.30,.31,.125),(-.47,.16,.25,.085),(.1,.42,.26,.17),(.67,.26,.38,.162),
 (1.17,.54,.33,.179),(1.59,.18,.37,.11),(2.14,.68,.34,.22),(2.76,.40,.34,.155),
 (.83,1.10,.33,.23),(2.46,1.21,.43,.20),(-1.03,1.24,.32,.21),(-2.78,1.01,.31,.22)]
silhouette=np.zeros((H,W),dtype='float32'); light_shape=silhouette.copy()
for i,(az,el,width,height) in enumerate(groups):
 center=vec(az,el); across=vec(az+np.pi/2,0);up=np.cross(center,across)*-1
 facing=dx*center[0]+dy*center[1]+dz*center[2]
 active=facing>.78
 if not np.any(active):continue
 u=((dx*across[0]+dy*across[1]+dz*across[2])[active]).astype('float32')
 v=((dx*up[0]+dy*up[1]+dz*up[2])[active]).astype('float32')
 envelope=np.full(u.shape,100,dtype='float32'); volume=np.zeros_like(u)
 count=6 if width>.29 else 5
 for j,offset in enumerate(np.linspace(-.75,.78,count)):
  li=width*(.255+rng.random()*.15)
  ve=height*(.26+rng.random()*.28)*(1.02-.36*abs(offset))
  baseline=-height*(.17+.11*abs(offset)) + height*(.13+.34*np.exp(-offset**2*5))*rng.uniform(.8,1.2)
  cu=offset*width
  for x,y,rx,ry in [(cu,baseline,li,ve),(cu,baseline-height*.095,li*.88,ve*.58)]:
   r=((u-x)/rx)**2+((v-y)/ry)**2
   envelope=np.minimum(envelope,r)
   bulb=np.sqrt(np.clip(1.-r,0.,1.))
   volume=np.maximum(volume,bulb*.63+np.clip((v-y)/ry,-1.,1.)*.22+.08)
 alpha=(1.-ease(.93,1.04,envelope)) * ease(-.60,-.28,v/height)
 old=silhouette[active]; take=alpha>old
 silhouette[active]=np.maximum(old,alpha)
 light_shape[active]=np.where(take,np.clip(volume*.57+ease(-.33,.32,v/height)*.63,0.,1.),light_shape[active])
styles={
'day':("1766bf","6cc3ec","e5d7c5","e1e9fa","fff7e6"),
'dawn':("5c91c5","a9c5e5","f9c4a0","d9d2ec","fff3d4"),
'dusk':("3e4c96","879acf","f3b39f","9a86bc","ffd1c2"),
'night':("17204d","353978","655a83","373663","85779b")}
for name,(zen,mid,horizon,cloudlow,cloudhigh) in styles.items():
 g=mix(color(mid),color(zen),ease(.11,.94,dy));g=mix(g,color(horizon),(1-ease(.0,.25,dy))*.73)
 g=mix(g,color(horizon)*.77,ease(.0,.64,-dy))
 cloud=mix(color(cloudlow),color(cloudhigh),light_shape)
 soft=silhouette*(.94 if name!='night' else .79)
 g=mix(g,cloud,soft)
 if name=='night':
  for j in range(570):
   x=int(rng.integers(0,W));y=int(rng.integers(80,460))
   if silhouette[y,x]<.055:
    g[y,x]=np.minimum(1.,g[y,x]+rng.uniform(.10,.24))
 Image.fromarray(np.uint8(np.clip(g*255,0,255)),'RGB').save(out/f'{name}-cartoon.jpg',quality=91,optimize=True)
