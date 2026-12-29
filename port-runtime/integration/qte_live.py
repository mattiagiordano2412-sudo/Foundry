"""Exact visible mini-tutorial cue classifier; independent of mini-box measure/reflow.
No game logic, timing, input emulation, art replacement or raw prose included.
Apply after mini layout modules, copy qte_visible_catalog.h/qte_visible_hashes.inc to port-input.
"""
CODE=r'''
#include "qte_visible_catalog.h"
static USMQTEVisibleRun r8_qte_visible_run;
static uint32_t r8_qte_visible_actor;static uint64_t r8_qte_visible_seen;
static unsigned r8_qte_reported;
/* Actual type-1 mini hint PanelQuad render from the real trace, before any
   layout/geometry measurement. The last visible gradient child precedes text. */
static void r8_qte_visible_quad(Ctx*c){
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu||LD32(sp+16)!=0x60d1e7u)return;
 uint32_t a=LD32(sp+12);if(!r8_mini_valid(a)||LD32(a+0xb0)!=1||c->esi!=LD32(a+0xa0))return;
 r8_qte_visible_actor=a;r8_qte_visible_seen=usm_now_ns();usm_qte_visible_begin(&r8_qte_visible_run);
}
static void r8_qte_visible_text(Ctx*c,uint32_t sp){
 uint64_t now=usm_now_ns();uint32_t a=r8_qte_visible_actor;
 if(!now||!r8_qte_visible_seen||now<r8_qte_visible_seen||now-r8_qte_visible_seen>=180000000ull||
    !r8_mini_valid(a)||LD32(a+0xb0)!=1||!title_mem(sp,0x100)||LD32(sp)!=0x617bd8u)return;
 /* Original mini draw 60d160 calls actor+0xa8 text vtable+54, returns
    60d435. Actual wrapped body reaches NGL via 617960, 617bd3 call;
    its stack+68 is a float, not its parent's return. Check bounded chain. */
 bool chain=false;for(unsigned i=36;i<0x100;i+=4)if(LD32(sp+i)==0x60d435u){chain=true;break;}
 if(!chain)return;
 uint32_t p=LD32(sp+8);char body[513];size_t n=0;bool complete=false;
 for(;n<sizeof body-1;n++){if(p>UINT32_MAX-(uint32_t)n||!title_mem(p+(uint32_t)n,1))break;body[n]=(char)LD8(p+(uint32_t)n);if(!body[n]){complete=true;break;}}
 if(!complete||!n)return;
 uint32_t mask=usm_touch_prompt_mask(body)|usm_touch_tutorial_quoted_mask(body);
 if(mask)usm_pad_note_prompt(mask,now); /* ordinary PUNCH/KICK glow, not invented QTE */
 unsigned kind=usm_qte_visible_line(&r8_qte_visible_run,body);
 if(kind){usm_pad_note_gesture_hint(kind,now);if(kind!=r8_qte_reported){r8_qte_reported=kind;vlog("[R8QTE] exact visible mini gesture=%u\n",kind);}}
}
'''
def transform_hud(s):
 marker='void f_77afe0(Ctx*c){';assert s.count(marker)==1;s=s.replace(marker,CODE+'\n'+marker+'\n r8_qte_visible_quad(c);')
 marker='void f_779c40(Ctx*c){';assert s.count(marker)==1;s=s.replace(marker,marker+'\n r8_qte_visible_text(c,c->esp);')
 return s

def transform_prompts(s):
 marker='if(text){uint64_t t=usm_now_ns();usm_pad_note_prompt(mobile_prompt_actions(text),t);usm_pad_note_gesture_hint(mobile_prompt_gesture(text),t);}'
 assert s.count(marker)==1
 # Layout can execute without presenting, so no standalone gesture publish here.
 return s.replace(marker,'if(text)usm_pad_note_prompt(mobile_prompt_actions(text),usm_now_ns());')
