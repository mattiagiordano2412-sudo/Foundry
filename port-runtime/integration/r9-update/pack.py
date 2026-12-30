#!/usr/bin/env python3
import argparse,struct,pathlib,json,subprocess
from encode_layout import encode as encode_layout
from encode_module import encode_module
from encode_content import encode_content
p=argparse.ArgumentParser()
p.add_argument('--key',required=True);p.add_argument('--version',type=int,required=True);p.add_argument('--config',type=pathlib.Path,required=True);p.add_argument('--dds',action='append',default=[],help='HEXHASH=path');p.add_argument('out',type=pathlib.Path)
a=p.parse_args();cfg=json.loads(a.config.read_text())
keys={'camera_gain':(1,50,150),'invert_x':(2,0,1),'invert_y':(3,0,1),'touch_opacity':(4,35,100),'color_grade':(5,0,3),'touch_policy':(6,0,1),'camera_framing':(7,100,112)}
items={}
for k,v in cfg.items():
 if k=="content_overlay":
  items[10]=encode_content(v['base_root'],v['entries'])
  continue
 if k=="guest_wasm_record":
  r=pathlib.Path(v).read_bytes()
  if len(r)<48 or len(r)>2128 or r[:8]!=b"USMWASM1":raise ValueError(k)
  items[11]=r
  continue
 if k=="gameplay_lua":
  items[9]=encode_module(v)
  continue
 if k=="layout_profile":
  items[8]=encode_layout(v)
  continue
 i,lo,hi=keys[k]
 if type(v)!=int or not lo<=v<=hi:raise ValueError(k)
 items[i]=struct.pack('<I',v)
for d in a.dds:
 h,f=d.split('=',1);i=int(h,16)
 if i in items or i<=11:raise ValueError('duplicate/reserved')
 items[i]=pathlib.Path(f).read_bytes()
assert 9<a.version<=0xffffffff and 1<=len(items)<=32
blob=b'USMDATA2'+struct.pack('<III',9,a.version,len(items))+b''.join(struct.pack('<II',i,len(v))+v for i,v in sorted(items.items()))
assert len(blob)+256<=64*1024*1024
sig=subprocess.check_output(['openssl','dgst','-sha256','-sign',a.key],input=blob)
assert len(sig)==256
a.out.write_bytes(blob+sig)
