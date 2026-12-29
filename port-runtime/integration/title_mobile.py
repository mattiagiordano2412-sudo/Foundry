"""Title-only native mobile reflow: exact PE class and original named panel objects.
The original FE mouse dispatcher remains authoritative. No resource substitution.
"""
CODE=r'''
#include <stdbool.h>
#include "android_heap.h"
static uint32_t usm_title_actor;static uint64_t usm_title_seen;
static bool title_mem(uint32_t a,size_t n){
 if(!rc_guest||!a||!n||a>=0x80000000u||n>(size_t)(0x80000000u-a))return false;
 uintptr_t b=(uintptr_t)rc_guest;if(b>UINTPTR_MAX-a||b+a>UINTPTR_MAX-(n-1))return false;
 return usm_heap_contains((const void*)(b+a))&&usm_heap_contains((const void*)(b+a+n-1));
}
static bool title_valid(uint32_t a){
 if(!title_mem(a,0x110)||LD32(a)!=0x8946f8u||LD16(a+0x104)>=6u)return false;
 for(unsigned i=0;i<6;i++){uint32_t p=LD32(a+0xec+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;}
 return true;
}
static bool title_stable(uint32_t a){
 if(!title_valid(a))return false;
 uint32_t enter=LD32(a+0xe8),exit=LD32(a+0xe4);
 return title_mem(enter,0x2e)&&title_mem(exit,0x2e)&&!LD8(enter+0x2d)&&!LD8(exit+0x2d);
}
static bool title_pointer_ready(uint32_t a){
 if(!title_valid(a))return false;
 uint32_t exit=LD32(a+0xe4);return title_mem(exit,0x2e)&&!LD8(exit+0x2d);
}
static bool title_recent(void){uint64_t t=usm_now_ns();return usm_title_seen&&t>=usm_title_seen&&t-usm_title_seen<180000000ull&&title_valid(usm_title_actor);}
/* Native title ignores WM_LBUTTONUP while its own selection animation is running (623892).
   Hold the queued release, not the UI thread, until that real state settles. */
bool usm_title_defer_up(void){
 static uint64_t since;
 if(!title_recent()||!title_pointer_ready(usm_title_actor)){since=0;return false;}
 uint32_t anim=LD32(usm_title_actor+0xe8);
 if(!title_mem(anim,0x2e)||!LD8(anim+0x2d)){since=0;return false;}
 uint64_t now=usm_now_ns();if(!since)since=now;
 if(now<since||now-since>=1500000000ull){since=0;return false;}
 return true;
}
static float title_row_y(unsigned i){return 87.f+66.f*i;}
/* Screen logical coordinates, after undoing HUD fit; user sees these same six cells. */
static int title_hit(int32_t x,int32_t y){
 if(x<304||x>=594||y<54||y>=450)return -1;
 return (y-54)/66;
}
static float title_unx(float x){Hud h;return hud_get(&h)?UnX(&h,x):x;}
static float title_uny(float y){Hud h;return hud_get(&h)?UnY(&h,y):y;}
static void title_remember(uint32_t a){
 usm_title_actor=a;usm_title_seen=usm_now_ns();
 static bool logged;
 if(!logged){logged=true;for(unsigned i=0;i<2;i++){
  uint32_t p=LD32(a+0xb8+4*i);if(!title_mem(p,0x48))continue;uint32_t vt=LD32(p);
  if(!title_mem(vt,0x5c))continue;
  vlog("[TITLE] highlight slot=%u object=%08x vt=%08x draw=%08x list=%08x count=%u mesh=%08x\n",i,p,vt,LD32(vt+0x58),LD32(p+0x24),LD32(p+0x20),LD32(p+0x30));
 }}
}
/* The old native title's GetCursorPos path scales actual client pixels back to 640x480.
   Read the exact current title text anchors (vtable d4/d8 -> +34/+38), not guessed baselines.
   Map a tap on an enlarged row into the original hitbox. The guest still performs the
   original visible/disabled/transition checks and real confirm action. */
bool usm_title_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!title_recent())return false;
 if(!title_pointer_ready(usm_title_actor)){*x=-32;*y=-32;return true;}
 int i=title_hit(*x,*y);if(i<0){*x=-32;*y=-32;return true;}
 uint32_t p=LD32(usm_title_actor+0xec+4*(unsigned)i),g=0;
 if(!title_mem(0x96191cu,4))return false;g=LD32(0x96191cu);
 if(!title_mem(g,0x120))return false;uint32_t w=LD32(g+0x118),h=LD32(g+0x11c);
 if(w<160||w>8192||h<120||h>8192)return false;
 float tx=LDF32(p+0x34)+24.f,ty=LDF32(p+0x38);
 if(!isfinite(tx)||!isfinite(ty)||tx<0||tx>640||ty<0||ty>480)return false;
 *x=(int32_t)lroundf(tx*w/640.f);*y=(int32_t)lroundf(ty*h/480.f);return true;
}
static bool title_panel_name(uint32_t panel,const char*expected){
 if(!title_mem(panel,0x48))return false;uint32_t p=LD32(panel+0x44);
 size_t n=strlen(expected)+1;return title_mem(p,n)&&!memcmp(H(p),expected,n);
}
static bool title_quad_reflow(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_valid(c->ebx)||!title_mem(q,0x64))return false;
 uint32_t a=c->ebx,p=c->esi,caller=LD32(c->esp+16);if(!title_mem(p,0x48))return false;
 title_remember(a);
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 float nl=0,nr=0,nt=0,nb=0;
 if(caller==0x6139f8u&&title_panel_name(p,"mm_logo_medium")){float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f;float w=fminf(250.f,305.f*(291.f/244.f)/d),h=w*d/(291.f/244.f);
   nl=150.f-w*.5f;nr=150.f+w*.5f;nt=240.f-h*.5f;nb=240.f+h*.5f;}
 else if(caller==0x613a17u&&p==LD32(a+0xc0)&&title_panel_name(p,"mm_textbox_frame")){nl=304;nr=594;nt=40;nb=468;}
 else if(caller==0x613a17u&&p==LD32(a+0xc4)&&title_panel_name(p,"mm_textbox_gradient")){nl=311;nr=587;nt=47;nb=461;}
 else if(caller==0x613a17u&&title_panel_name(p,"mm_textbox_outline")){nl=309;nr=589;nt=45;nb=463;}
 else if(caller==0x613a2fu&&(p==LD32(a+0xb8)||p==LD32(a+0xbc))){
   /* Original two-layer slanted selection art; preserve shape, texture, z and relative outline. */
   unsigned i=LD16(a+0x104);float cy=title_row_y(i);
   uint32_t first=LD32(a+0xec),selected=LD32(a+0xec+4*i);
   float delta=LDF32(selected+0x38)-LDF32(first+0x38);if(!isfinite(delta))return false;
   nl=307+(l-138.f)*.58f;nr=591+(r-623.f)*.58f;nt=cy-29+(t-240.f-delta)*.35f;nb=cy+29+(b-269.f-delta)*.35f;
 }else return false;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));}
 return true;
}
static bool title_text_reflow(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||!title_mem(c->esi,0x68)||LD32(c->esi)!=0x879fe0u)return false;
 uint32_t caller=LD32(sp+68),a=LD32(sp+44),p=c->esi;int row=-1;
 if(caller==0x613a47u&&title_valid(a)){
   for(unsigned i=0;i<6;i++)if(LD32(a+0xec+4*i)==p){row=(int)i;break;}
   if(row<0)return false;title_remember(a);
 }else if(caller==0x6191e8u&&title_recent()&&p==LD32(usm_title_actor+0xd0)){a=usm_title_actor;}
 else return false;
 float rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32);
 if(!isfinite(rawx)||!isfinite(rawy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy))return false;
 float f=row<0?1.12f:1.40f;
 /* Original alignment comes from FEText's actual raw anchor, not a new text renderer. */
 STF32(sp+12,title_unx((row<0?324.f:329.f)+(x-rawx)*f));
 STF32(sp+16,title_uny((row<0?25.f:title_row_y((unsigned)row))+(y-rawy)*f));
 STF32(sp+28,sx*f);STF32(sp+32,sy*f);return true;
}
'''
def transform(s):
    anchor='void f_594df0(Ctx* c) {'
    assert s.count(anchor)==1
    s=s.replace(anchor,CODE+'\n'+anchor)
    # The title's own original art now occupies full-screen logical space; leave other menus unchanged.
    old='if ((ra == 0x6191f3u || ra == 0x60c107u) && HUD_BB(h)) {'
    assert s.count(old)==1;s=s.replace(old,'if ((ra == 0x6191f3u || ra == 0x60c107u) && !title_recent() && HUD_BB(h)) {')
    for name in ('77afe0','779c40'):
        anchor='void f_'+name+'(Ctx* c) {'
        assert s.count(anchor)==1;s=s.replace(anchor,'static void title_original_'+name+'(Ctx* c) {')
    s+=r'''
void f_77afe0(Ctx*c){
 uint32_t q=title_mem(c->esp,8)?LD32(c->esp+4):0,save[8];bool changed=false;
 if(title_mem(q,0x64)){for(unsigned i=0;i<4;i++){save[i*2]=LD32(q+20*i);save[i*2+1]=LD32(q+20*i+4);}changed=title_quad_reflow(c,q);}
 title_original_77afe0(c);
 if(changed)for(unsigned i=0;i<4;i++){ST32(q+20*i,save[i*2]);ST32(q+20*i+4,save[i*2+1]);}
}
void f_779c40(Ctx*c){
 uint32_t sp=c->esp,save[4];bool changed=false;
 if(title_mem(sp,36)){save[0]=LD32(sp+12);save[1]=LD32(sp+16);save[2]=LD32(sp+28);save[3]=LD32(sp+32);changed=title_text_reflow(c,sp);}
 title_original_779c40(c);
 if(changed){ST32(sp+12,save[0]);ST32(sp+16,save[1]);ST32(sp+28,save[2]);ST32(sp+32,save[3]);}
}
'''
    return s
def transform_user32(s):
    anchor='    usm_pad_native_pointer_cursor(&x,&y);ST32(out,(uint32_t)x);ST32(out+4,(uint32_t)y);c->eax=1;'
    assert s.count(anchor)==1
    s=s.replace(anchor,'    extern bool usm_title_map_cursor(int32_t*,int32_t*);\n    if(usm_pad_native_pointer_cursor(&x,&y))usm_title_map_cursor(&x,&y);ST32(out,(uint32_t)x);ST32(out+4,(uint32_t)y);c->eax=1;')
    anchor='if(!out||!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),(ARG(4)&1u)!=0)){c->eax=0;return;}'
    assert s.count(anchor)==1
    s=s.replace(anchor,'''extern bool usm_title_defer_up(void);
    bool remove=(ARG(4)&1u)!=0;
    if(!out||!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),false)){c->eax=0;return;}
    if(m.message==USM_WM_LBUTTONUP&&usm_title_defer_up()){c->eax=0;return;}
    if(remove&&!usm_pad_native_pointer_peek(&m,ARG(1),ARG(2),ARG(3),true)){c->eax=0;return;}''')
    return s

