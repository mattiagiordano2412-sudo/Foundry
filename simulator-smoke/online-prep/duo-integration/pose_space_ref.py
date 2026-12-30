"""Pure row-vector root-relative skin pose math (no game or network access).
Original NGL flag4 actual world matrices: bone_world * inverse(root) -> relative.
No peer rendering when invalid root/affine; no naive lerp of rotating bases.
"""
from math import sqrt, acos, sin, isfinite

def mul(a,b):
 return tuple(sum(a[r*4+k]*b[k*4+c] for k in range(4)) for r in range(4) for c in range(4))
def affine(m):
 return len(m)==16 and all(isfinite(x) and abs(x)<100_000 for x in m) and max(abs(m[i]) for i in (3,7,11))<.002 and abs(m[15]-1)<.002

def components(m):
 if not affine(m):return None
 r=[m[i:i+3] for i in (0,4,8)];scale=[sqrt(sum(x*x for x in p)) for p in r]
 if min(scale)<1e-4 or max(scale)>16:return None
 q=[[x/s for x in p] for p,s in zip(r,scale)]
 if max(abs(sum(q[i][k]*q[j][k] for k in range(3))) for i in range(3) for j in range(i))>.02:return None
 det=q[0][0]*(q[1][1]*q[2][2]-q[1][2]*q[2][1])-q[0][1]*(q[1][0]*q[2][2]-q[1][2]*q[2][0])+q[0][2]*(q[1][0]*q[2][1]-q[1][1]*q[2][0]);
 if det<.98 or det>1.02:return None
 return q,scale,tuple(m[12:15])
def rigid_inverse(m):
 c=components(m)
 if c is None or max(abs(s-1) for s in c[1])>.015:raise ValueError('root not rigid')
 # Original f_4150e0 transposes 3x3 and transforms negative translation.
 q=[m[i:i+3] for i in (0,4,8)];p=m[12:15];rt=[[q[j][i] for j in range(3)] for i in range(3)];t=[-sum(p[k]*rt[k][j] for k in range(3)) for j in range(3)]
 return tuple(x for row in rt for x in (*row,0))+tuple((*t,1))
def relative(root,palette):
 inv=rigid_inverse(root)
 if not palette or len(palette)>128 or not all(affine(m) for m in palette):raise ValueError('palette not affine')
 return tuple(mul(m,inv) for m in palette)
def world(root,palette):
 rigid_inverse(root)
 if not palette or len(palette)>128 or not all(affine(m) for m in palette):raise ValueError('palette not affine')
 return tuple(mul(m,root) for m in palette)
def quat(row):
 # transpose row convention to standard column rotation.
 a=[[row[j][i] for j in range(3)] for i in range(3)];tr=a[0][0]+a[1][1]+a[2][2]
 if tr>0:
  s=sqrt(tr+1)*2;q=( (a[2][1]-a[1][2])/s,(a[0][2]-a[2][0])/s,(a[1][0]-a[0][1])/s,s*.25)
 else:
  i=max(range(3),key=lambda j:a[j][j]);j=(i+1)%3;k=(i+2)%3;s=sqrt(1+a[i][i]-a[j][j]-a[k][k])*2;v=[0]*3;v[i]=s*.25;v[j]=(a[j][i]+a[i][j])/s;v[k]=(a[k][i]+a[i][k])/s;q=(*v,(a[k][j]-a[j][k])/s)
 z=sqrt(sum(x*x for x in q));return tuple(x/z for x in q)
def slerp(a,b,t):
 d=sum(x*y for x,y in zip(a,b));
 if d<0:b=tuple(-x for x in b);d=-d
 d=max(-1,min(1,d))
 if d>.9995:q=tuple(x+(y-x)*t for x,y in zip(a,b))
 else:
  th=acos(d);s=sin(th);q=tuple((sin((1-t)*th)*x+sin(t*th)*y)/s for x,y in zip(a,b))
 z=sqrt(sum(x*x for x in q));return tuple(x/z for x in q)
def compose(q,scale,p):
 x,y,z,w=q;rows=((1-2*(y*y+z*z),2*(x*y+z*w),2*(x*z-y*w)),(2*(x*y-z*w),1-2*(x*x+z*z),2*(y*z+x*w)),(2*(x*z+y*w),2*(y*z-x*w),1-2*(x*x+y*y)))
 return tuple(v for row,s in zip(rows,scale) for v in (*(x*s for x in row),0))+tuple((*p,1))
def blend_local(a,b,t):
 if len(a)!=len(b) or not 1<=len(a)<=128 or not 0<=t<=1 or not all(affine(m) for m in (*a,*b)):raise ValueError('mismatch')
 out=[];held=0
 for am,bm in zip(a,b):
  ca,cb=components(am),components(bm)
  if ca is None or cb is None:
   # Authentic complete nearest sample for non-rigid/degenerate bone. Never invent or lerp a malformed basis.
   out.append(am if t<.5 else bm);held+=1;continue
  q=slerp(quat(ca[0]),quat(cb[0]),t);scale=tuple(x+(y-x)*t for x,y in zip(ca[1],cb[1]));p=tuple(x+(y-x)*t for x,y in zip(ca[2],cb[2]));out.append(compose(q,scale,p))
 return tuple(out),held
