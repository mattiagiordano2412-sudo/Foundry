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

# R8: independent camera sample consumption and continuously scaled movement.
# Install after R7 input() and pad_edge_delivery.transform().
def camera_stability(s):
 s=one(s,'USMPad edge=usm_pad_guest_snapshot(usm_now_ns(),!options_menu_is_open()&&cb>=58);',
       'USMPad edge=usm_pad_guest_snapshot_ex(usm_now_ns(),!options_menu_is_open()&&cb>=58,!options_menu_is_open()&&cb>=24);')
 s=one(s,'USMPad edge=usm_pad_guest_snapshot(usm_now_ns(),!options_menu_is_open()&&!peek&&out&&max>=10&&sz>=16);',
       'USMPad edge=usm_pad_guest_snapshot_ex(usm_now_ns(),!options_menu_is_open()&&!peek&&out&&max>=10&&sz>=16,false);')
 s=one(s,'int rx = edge.rx;\n    int ry = edge.ry;',
       'int rx = options_menu_is_open()?0:edge.rx;\n    int ry = options_menu_is_open()?0:edge.ry;')
 # Original axis conversion has a discontinuous cliff at +/-3500. Map
 # movement smoothly from 3% noise floor, while relative look is calibrated
 # at its source and is converted without a second arbitrary deadzone.
 a='''static int32_t axis(int v, int i) {
    /* v: -32768..32767
       Deadzone: +/- 3500 */
    if (v > -3500 && v < 3500) v = 0;
    double t = (v + 32768.0) / 65535.0;'''
 b='''static int32_t axis(int v, int i) {
    double t = ((double)v + 32768.0) / 65535.0;'''
 s=one(s,a,b)
 anchor='static void pad_state(uint32_t out, uint32_t cb) {'
 s=one(s,anchor,'''/* Preserve direction on a circular stick; retain full endpoint. */
static void movement_axes(int *x,int *y) {
    double r=hypot((double)*x,(double)*y);
    if(r<=983.0){*x=*y=0;return;}
    double n=fmin((r-983.0)/(32767.0-983.0),1.0)*32767.0/r;
    *x=(int)lround(*x*n);*y=(int)lround(*y*n);
}

'''+anchor)
 if '#include <math.h>' not in s:
  s=one(s,'#include "pad.h"','#include "pad.h"\n#include <math.h>')
 s=one(s,'''    int32_t a[6] = {
        axis(g_lstick.x, 0),
        axis(-g_lstick.y, 1),''','''    int lx=options_menu_is_open()?0:edge.lx,ly=options_menu_is_open()?0:edge.ly;
    movement_axes(&lx,&ly);
    int32_t a[6] = {
        axis(lx, 0),
        axis(-ly, 1),''')
 # UI-only keyboard navigation. Original gamepad map remains intact;
 # no synthetic keyboard arrows from the analog thumb in gameplay.
 a='''    KEY(K_UP, up);
    KEY(K_DOWN, dn);
    KEY(K_LEFT, lf);
    KEY(K_RIGHT, rt);'''
 b='''    if(usm_pad_context_mode()==USM_TOUCH_NATIVE_MENU){
        KEY(K_UP, up);
        KEY(K_DOWN, dn);
        KEY(K_LEFT, lf);
        KEY(K_RIGHT, rt);
    }'''
 s=one(s,a,b)
 # In-world POV may carry real D-pad controls, but must not duplicate
 # analog axes as digital turn steps. Menu fallback remains unchanged.
 a='''    uint32_t pov = up ?'''
 b='''    if(usm_pad_context_mode()==USM_TOUCH_WORLD){
        up=(guest_buttons&HidNpadButton_Up)!=0;
        dn=(guest_buttons&HidNpadButton_Down)!=0;
        lf=(guest_buttons&HidNpadButton_Left)!=0;
        rt=(guest_buttons&HidNpadButton_Right)!=0;
    }
    uint32_t pov = up ?'''
 s=one(s,a,b)
 return s
