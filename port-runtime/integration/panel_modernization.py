"""Experimental source-only post-dismiss S01 projection adaptation.
Do not apply unless actual same-route host replay verifies no scene/camera regression.
No original copied asset data or generated AOT source in this module.
"""
def one(s,a,b):
 assert s.count(a)==1,(a,s.count(a))
 return s.replace(a,b)
def func(s,anchor,transform):
 i=s.index(anchor);j=s.index('\n}\n',i)
 return s[:i]+transform(s[i:j])+s[j:]
def hud(s):
 s=one(s,'static uint32_t tutorial_actor;','#include "panel_scope.h"\nstatic uint32_t tutorial_actor;\nstatic bool panel_sense_header;')
 s=one(s,' bool new_popup=a!=tutorial_actor||!tutorial_recent();',' bool new_popup=a!=tutorial_actor||!tutorial_recent();\n if(new_popup)panel_sense_header=false;')
 s=one(s,' if(!header&&!ok&&!body)return false;', ''' if(!header&&!ok&&!body)return false;
 if(header&&LD32(a+0x9c)==1u&&title_mem(sp,12)){
    uint32_t p=LD32(sp+8),h=2166136261u;unsigned n=0;bool end=false;
    for(;n<64;n++){if(p>UINT32_MAX-n||!title_mem(p+n,1))break;uint8_t v=LD8(p+n);if(!v){end=true;break;}h=(h^v)*16777619u;}
    panel_sense_header=end&&panel_sense_header_hash(n,h);
 }
''')
 s+='''\n/* Only historical marker of exact original modal with currently invalid actor. */
bool usm_panel_dead_tutorial_mark(void){
 return panel_sense_header&&panel_dead_mark(usm_now_ns(),tutorial_seen,atomic_load(&usm_direct_menu_seen),tutorial_valid(tutorial_actor));
}
'''
 return s
def d3d(s):
 s+='''\n#include "pad.h"
#include "panel_scope.h"
/* The original callsite has already dereferenced actor through +0x142.
 * Only accept its validated original camera-panel owner mapped in guest heap. */
int usm_panel_expand(uint32_t ret,uint32_t owner,uint32_t actor,uint32_t parent,float x,float y,float r,float b){
 extern bool usm_loading_active(void),usm_mini_hint_active(void),usm_direct_menu_active(void),usm_tutorial_pointer_active(void),usm_panel_dead_tutorial_mark(void);
 extern int usm_heap_contains(const void*);
 if(ret!=0x73a195u||!owner||owner>0x7fffffb0u||!usm_heap_contains((const void*)RC_P(owner))||!usm_heap_contains((const void*)RC_P(owner+0x48)))return 0;
 uint32_t vt=LD32(owner);if(vt!=0x8aa32cu||!panel_default_camera(parent,LD32(0x96f7d4),LD32(actor+0x44),LD32(actor+0x13c)))return 0;
 bool dead=usm_panel_dead_tutorial_mark();
 return panel_scope_ok(ret,vt,LD32(owner+0x2c),LD8(owner+0x48),LD8(actor+0x141),LD8(actor+0x142),
 usm_pad_context_mode()==USM_TOUCH_WORLD,usm_pad_menu_is_open(),usm_loading_active(),usm_mini_hint_active(),
 (usm_direct_menu_active()||usm_tutorial_pointer_active())&&!dead,dead,LD8(0x96ff99)||LD8(0x96ff9a),usm_pad_hero_slot_get()>=0,x,y,r,b);
}
'''
 return s
