"""Original profile keyboard and larger native OK; apply after title_mobile.
No replacement profile, no raw names stored or logged, no guest writes outside original event path.
"""
CODE=r'''
#include "profile_keyboard.h"
#include <pthread.h>
#include <stdlib.h>
#include <stdatomic.h>
static _Atomic uint64_t profile_seen;
static _Atomic bool profile_ready;
static _Atomic int profile_text_l,profile_text_t,profile_text_r,profile_text_b,profile_ok_x,profile_ok_y;
static uint32_t profile_actor;
static pthread_mutex_t profile_key_lock=PTHREAD_MUTEX_INITIALIZER;
static USMProfileKeys profile_keys;
static bool profile_valid(uint32_t a){
 if(!title_mem(a,0x148)||LD32(a)!=0x895790u||LD16(a+0x138)>=8u)return false;
 for(unsigned i=0;i<8;i++){uint32_t p=LD32(a+0xc4+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;}
 uint32_t ok=LD32(a+0x144);return title_mem(ok,0x68)&&LD32(ok)==0x879fe0u;
}
static bool profile_stable(uint32_t a){
 if(!profile_valid(a))return false;
 uint32_t anim=LD32(a+0xac);
 return title_mem(anim,0x2e)&&!LD8(anim+0x2d);
}
bool usm_profile_active(void){
 uint64_t now=usm_now_ns(),seen=atomic_load(&profile_seen);
 return seen&&now>=seen&&now-seen<180000000ull&&atomic_load(&profile_ready);
}
bool usm_profile_keyboard_hit(float x,float y){
 if(!isfinite(x)||!isfinite(y)||!usm_profile_active())return false;x*=640.f;y*=480.f;
 return x>=atomic_load(&profile_text_l)&&x<=atomic_load(&profile_text_r)&&y>=atomic_load(&profile_text_t)&&y<=atomic_load(&profile_text_b);
}
static bool profile_game_context(void){
 uint64_t seen=atomic_load(&profile_seen);
 return usm_profile_active()&&profile_stable(profile_actor)&&(!title_recent()||usm_title_seen<=seen);
}
bool usm_profile_key_enqueue(uint32_t ascii){
 if(!usm_profile_active()||!usm_profile_key_valid(ascii))return false;
 pthread_mutex_lock(&profile_key_lock);bool r=usm_profile_keys_push(&profile_keys,ascii);pthread_mutex_unlock(&profile_key_lock);return r;
}
void usm_profile_clear_keys(void){pthread_mutex_lock(&profile_key_lock);usm_profile_keys_clear(&profile_keys);pthread_mutex_unlock(&profile_key_lock);}
bool usm_profile_key_peek(USMNativeMsg*out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove){
 pthread_mutex_lock(&profile_key_lock);bool r=false;
 if(profile_game_context())r=usm_profile_keys_peek(&profile_keys,out,hwnd,min,max,remove);
 else usm_profile_keys_clear(&profile_keys);
 pthread_mutex_unlock(&profile_key_lock);return r;
}
bool usm_profile_key_dispatch_allowed(uint32_t ascii){return usm_profile_key_valid(ascii)&&profile_game_context();}
static float profile_hudx(float x){Hud h;return hud_get(&h)?HudX(&h,x):x;}
static float profile_hudy(float y){Hud h;return hud_get(&h)?HudY(&h,y):y;}
/* True profile Draw calls OK FEText at 613e3e/613e41. Its caller held the actor in ESI.
   Saved ESI at string hook sp+48, actual FEText object is c->esi. */
static bool profile_text_reflow(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||LD32(sp+68)!=0x613e41u)return false;
 uint32_t a=LD32(sp+48),p=c->esi;
 if(!profile_valid(a)||LD32(a+0x144)!=p)return false;
 float rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32);
 if(!isfinite(rawx)||!isfinite(rawy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy))return false;
 float l=10000,t=10000,r=-10000,b=-10000;
 for(unsigned i=0;i<8;i++){
  uint32_t q=LD32(a+0xc4+4*i);float xx=profile_hudx(LDF32(q+0x34)),yy=profile_hudy(LDF32(q+0x38));
  if(!isfinite(xx)||!isfinite(yy))return false;
  l=fminf(l,xx);r=fmaxf(r,xx);t=fminf(t,yy);b=fmaxf(b,yy);
 }
 if(l<0||r>640||t<0||b>480)return false;
 if(profile_actor!=a)usm_profile_clear_keys();
 profile_actor=a;
 atomic_store(&profile_text_l,(int)fmaxf(0,l-36));atomic_store(&profile_text_r,(int)fminf(640,r+36));
 atomic_store(&profile_text_t,(int)fmaxf(0,t-42));atomic_store(&profile_text_b,(int)fminf(480,b+42));
 atomic_store(&profile_ok_x,(int)lroundf(profile_hudx(rawx)));atomic_store(&profile_ok_y,(int)lroundf(profile_hudy(rawy)));
 atomic_store(&profile_ready,profile_stable(a));atomic_store(&profile_seen,usm_now_ns());
 const float f=1.65f;
 STF32(sp+12,rawx+(x-rawx)*f);STF32(sp+16,rawy+(y-rawy)*f);STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool marked;if(!marked){marked=true;vlog("[PROFILE] native keyboard ready; original OK anchor=%.1f,%.1f (no profile text logged)\n",(double)rawx,(double)rawy);}
 return true;
}
/* The original profile's actual mouse click test walks 16-byte rects from
   game+0x130..+0x134 (5a0330). Only remap to a rect containing the verified
   original OK FEText anchor, never guess any other button. */
bool usm_profile_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!profile_game_context())return false;
 if(abs(*x-atomic_load(&profile_ok_x))>56||abs(*y-atomic_load(&profile_ok_y))>34){*x=-32;*y=-32;return true;}
 if(!title_mem(0x96191cu,4))return false;
 uint32_t g=LD32(0x96191cu);
 if(!title_mem(g,0x138))return false;
 uint32_t w=LD32(g+0x118),h=LD32(g+0x11c),start=LD32(g+0x130),end=LD32(g+0x134);
 if(w<160||w>8192||h<120||h>8192||end<=start||end-start>64*16||(end-start)%16||!title_mem(start,end-start))return false;
 uint32_t ok=LD32(profile_actor+0x144);float ox=LDF32(ok+0x34),oy=LDF32(ok+0x38);
 for(uint32_t p=start;p<end;p+=16){
  int32_t l=(int32_t)LD32(p),t=(int32_t)LD32(p+4),r=(int32_t)LD32(p+8),b=(int32_t)LD32(p+12);
  if(l<0||t<0||r>640||b>480||r-l<2||b-t<2||ox<l||ox>r||oy<t||oy>b)continue;
  *x=(int32_t)lroundf((l+r)*.5f*w/640.f);*y=(int32_t)lroundf((t+b)*.5f*h/480.f);return true;
 }
 /* No verified original OK hitbox: reject this tap instead of accidental selection. */
 *x=-32;*y=-32;return true;
}
'''
def transform(s):
    anchor='void f_779c40(Ctx*c){'
    assert s.count(anchor)==1;s=s.replace(anchor,CODE+'\n'+anchor)
    anchor='changed=title_text_reflow(c,sp);'
    assert s.count(anchor)==1;s=s.replace(anchor,'changed=title_text_reflow(c,sp)||profile_text_reflow(c,sp);')
    return s
def transform_user32(s):
    anchor='#include "pad.h"'
    assert s.count(anchor)==1;s=s.replace(anchor,anchor+'\n#include "profile_keyboard.h"')
    anchor='''extern bool usm_title_defer_up(void);
    bool remove=(ARG(4)&1u)!=0;
    if(!out||!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),false)){c->eax=0;return;}
    if(m.message==USM_WM_LBUTTONUP&&usm_title_defer_up()){c->eax=0;return;}
    if(remove&&!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),true)){c->eax=0;return;}'''
    assert s.count(anchor)==1
    s=s.replace(anchor,'''extern bool usm_title_defer_up(void);
    bool remove=(ARG(4)&1u)!=0;
    if(!out){c->eax=0;return;}
    bool key=usm_pad_native_pointer_enabled()&&usm_profile_key_peek(&m,ARG(1),ARG(2),ARG(3),false);
    if(!key&&!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),false)){c->eax=0;return;}
    if(!key&&m.message==USM_WM_LBUTTONUP&&usm_title_defer_up()){c->eax=0;return;}
    if(remove&&!(key?usm_profile_key_peek(&m,ARG(1),ARG(2),ARG(3),true):usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),true))){c->eax=0;return;}''')
    anchor='if(msg!=USM_WM_MOUSEMOVE&&msg!=USM_WM_LBUTTONDOWN&&msg!=USM_WM_LBUTTONUP)return;'
    assert s.count(anchor)==1
    s=s.replace(anchor,'if(msg==USM_WM_KEYUP){if(!usm_profile_key_dispatch_allowed(LD32(p+8)))return;}else if(msg!=USM_WM_MOUSEMOVE&&msg!=USM_WM_LBUTTONDOWN&&msg!=USM_WM_LBUTTONUP)return;')
    anchor='if(usm_pad_native_pointer_cursor(&x,&y))usm_title_map_cursor(&x,&y);'
    assert s.count(anchor)==1
    s=s.replace(anchor,'if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);')
    return s

