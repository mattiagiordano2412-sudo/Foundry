#!/usr/bin/env python3
import struct,json,sys
NAMES=('jump','action','punch','kick','zip','swing','raw_zip')
def encode(p):
 if set(p)!= {'radar_center','actions'}:raise ValueError('layout fields')
 radar=p['radar_center'];a=p['actions'];occupied=set()
 if type(radar)!=int or not 90<=radar<=100 or set(a)!=set(NAMES):raise ValueError('radar/action set')
 out=b'ULP1'+struct.pack('<HH',radar,0)
 for i,name in enumerate(NAMES):
  v=a[name];assert set(v)=={'x','y','reveal'};x,y,m=(v[k] for k in ('x','y','reveal'))
  if any(type(n)!=int for n in (x,y,m)) or x not in (0,333,667,1000) or y not in (0,1000):raise ValueError(name)
  if (i==6 and (x,y)!=(1000,1000)) or (i!=6 and x==1000) or (x,y) in occupied:raise ValueError('overlap/reserved')
  occupied.add((x,y));mask=1 if i in (2,3) else 9 if i==6 else 0
  if m<0 or m&~mask:raise ValueError('unknown/restricted context mask')
  out+=struct.pack('<4H',x,y,m,0)
 assert len(out)==64;return out
if __name__=='__main__':open(sys.argv[2],'wb').write(encode(json.load(open(sys.argv[1]))))
