"""Exact R6 anchors; generated upstream drafts remain reproducible."""
def one(s,a,b):
 assert s.count(a)==1,a
 return s.replace(a,b)
def input(s):
 return one(s,'int rx = g_rstick.x;\n    int ry = g_rstick.y;','int rx = edge.rx;\n    int ry = edge.ry;')
def hud(s):
 a='void f_77afe0(Ctx*c){'
 return one(s,a,a+'''
 if(title_mem(c->esp,8)&&LD32(c->esp)==0x594e58u){c->target=LD32(c->esp);c->esp+=4;return;}
 if(title_mem(c->esp,20)&&LD32(c->esp)==0x6160ccu&&LD32(c->esp+16)==0x60e2a5u){
  uint32_t mgr=LD32(0x937b18u),meter=title_mem(mgr,0x18)?LD32(mgr+0x14):0;
  if(title_mem(meter,0x68)&&LD32(meter)==0x893f28u&&LD8(meter+4)&&LD8(meter+0x4c)&&
     LDF32(meter+0x48)<=0&&LD32(meter+0x40)==c->esi&&title_mem(c->esi,0x64)&&title_panel_name(c->esi,"FT_arrow_black"))
   usm_pad_escape_draw(meter,LDF32(meter+0x50));
 }
''')
def observer(s):
 a='void f_46e590(Ctx* restrict c) {'
 assert '0x46e598u' in s.split(a)[1].split('\n}')[0]
 return one(s,a,a+'\n  extern void usm_pad_escape_reader(uint32_t,unsigned);\n  usm_pad_escape_reader(c->ecx,LD32(c->ecx+0x48u));\n')
if __name__=='__main__':
 import sys
 from pathlib import Path
 src,out=map(Path,sys.argv[1:]);assert src.resolve()!=out.resolve();out.write_text(observer(src.read_text()))
