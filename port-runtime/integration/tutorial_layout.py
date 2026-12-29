"""Real native original hint-popup mobile scaling and direct OK touch.
Verified owner executable type/class, exact 60d72e matrix and 60dcb0 mouse handler.
Apply after title/profile/load/options and frontend menu context. No guest code or art changes.
"""
CODE=r'''
#include "touch_context.h"
static uint32_t tutorial_actor;
static uint64_t tutorial_seen;
static _Atomic uint64_t tutorial_public_seen;
static bool tutorial_valid(uint32_t a){
 if(!title_mem(a,0x10a)||LD32(a)!=0x893e78u||LD8(a+0x99)||LD8(a+0xa0))return false;
 unsigned type=LD32(a+0x9c),offset=type==1?0x48:type==2?0x3c:type==3?0x40:type==4?0x44:0x4c;
 uint32_t ok=LD32(a+0x8c),panel=LD32(a+offset);
 const char*gradient=type==1?"tb_big_gradient_hints":type==2?"tb_big_gradient_m_completed":type==3?"tb_big_gradient_m_failed":type==4?"tb_big_gradient_reward":NULL;
 return gradient&&title_mem(ok,0x68)&&LD32(ok)==0x879fe0u&&title_panel_name(panel,gradient);
}
static void tutorial_gate_log(uint32_t a,const char*stage){
 if(!title_mem(a,0x10a)||LD32(a)!=0x893e78u){vlog("[TUTORIALGATE] %s actor=%08x not class\n",stage,a);return;}
 uint32_t type=LD32(a+0x9c),off=type==1?0x48:type==2?0x3c:type==3?0x40:type==4?0x44:0x4c;
 uint32_t panel=LD32(a+off),ok=LD32(a+0x8c);
 vlog("[TUTORIALGATE] %s actor=%08x type=%u yes/no=%u scroll=%u hint=%u okvt=%08x valid=%u\n",stage,a,type,LD8(a+0x99),LD8(a+0xa0),(unsigned)title_panel_name(panel,"tb_big_gradient_hints"),title_mem(ok,4)?LD32(ok):0,(unsigned)tutorial_valid(a));
}
static bool tutorial_recent(void){
 uint64_t n=usm_now_ns();return tutorial_seen&&n>=tutorial_seen&&n-tutorial_seen<180000000ull&&tutorial_valid(tutorial_actor);
}
bool usm_tutorial_pointer_active(void){
 uint64_t t=atomic_load(&tutorial_public_seen),n=usm_now_ns();return t&&n>=t&&n-t<180000000ull;
}
static bool tutorial_ready(uint32_t a){
 if(!tutorial_valid(a))return false;
 uint32_t enter=LD32(a+0x90),exit=LD32(a+0x94),ok=LD32(a+0x8c);
 return title_mem(enter,0x2e)&&title_mem(exit,0x2e)&&!LD8(enter+0x2d)&&!LD8(exit+0x2d)&&
   (LD8(ok+0x10)&4)&&isfinite(LDF32(a+0xfc))&&isfinite(LDF32(a+0x100))&&LDF32(a+0xfc)>=LDF32(a+0x100);
}
static void tutorial_mark(uint32_t a){
 bool new_popup=a!=tutorial_actor||!tutorial_recent();
 tutorial_actor=a;tutorial_seen=usm_now_ns();atomic_store(&tutorial_public_seen,tutorial_seen);
 usm_touch_mark_direct_menu();
 if(LD32(a+0x9c)==1u)usm_pad_tutorial_seen(tutorial_seen,new_popup);else usm_pad_tutorial_forget();
 static bool logged;if(!logged){logged=true;uint32_t p=LD32(a+0x8c);vlog("[TUTORIAL] original hint reflow anchor=%.2f,%.2f\n",(double)LDF32(p+0x34),(double)LDF32(p+0x38));}
}
static float tut_x(float x){return 320.f+(x-320.f)*1.30f;}
static float tut_y(float y){return 260.f+(y-240.f)*1.65f;}
static float tut_ok_y(float y){return 342.f+(y-290.f)*2.12f;}
static bool tutorial_quad_reflow(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t a=LD32(c->esp+12),ra=LD32(c->esp+16);
 if(ra!=0x60d759u&&ra!=0x60d761u&&ra!=0x60d769u&&ra!=0x60d7a2u&&ra!=0x60d789u&&ra!=0x60d798u&&ra!=0x60d824u)return false;
 if(!tutorial_valid(a)){static bool once;if(!once){once=true;tutorial_gate_log(a,"quad");}return false;}
 if(ra==0x60d759u)tutorial_mark(a);
 if(!tutorial_recent()||a!=tutorial_actor)return false;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192)return false;}
 for(unsigned i=0;i<4;i++){
   float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
   float nx=tut_x(x),ny=ra==0x60d824u?tut_ok_y(y):tut_y(y);
   /* Preserve the original white spider's physical proportions and visible crest. */
   if(ra==0x60d769u){Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
      nx=320.f+(x-320.f)*.90f*hx;ny=4.f+(y-61.f)*.90f*hy;}
   STF32(q+20*i,title_unx(nx));STF32(q+20*i+4,title_uny(ny));
 }
 return true;
}
static bool tutorial_text_reflow(Ctx*c,uint32_t sp){
 if(!tutorial_recent()||!title_mem(sp,36))return false;
 uint32_t a=tutorial_actor,ra=LD32(sp),ob=c->esi,caller=title_mem(sp,72)?LD32(sp+68):0;
 bool header=ra==0x61774au&&caller==0x60d7c5u&&ob==LD32(a+0x78);
 bool ok=ra==0x61774au&&caller==0x60d81cu&&ob==LD32(a+0x8c);
 float x=LDF32(sp+12),y=LDF32(sp+16),z=LDF32(sp+20),sx=LDF32(sp+28),sy=LDF32(sp+32);
 bool body=ra==0x617bd8u&&fabsf(z-162.5f)<.025f&&x>=120&&x<=520&&y>=135&&y<=280;
 if(!header&&!ok&&!body)return false;
 if(body&&LD32(tutorial_actor+0x9c)==1u&&title_mem(sp,12)){
    uint32_t p=LD32(sp+8);char bodytext[1024];size_t n=0;bool complete=false;
    for(;n<sizeof bodytext-1;n++){
        if(p>UINT32_MAX-n||!title_mem(p+(uint32_t)n,1))break;
        bodytext[n]=(char)LD8(p+(uint32_t)n);if(!bodytext[n]){complete=true;break;}
    }
    if(complete){
        uint32_t mask=usm_touch_prompt_mask(bodytext)|usm_touch_tutorial_quoted_mask(bodytext);
        usm_pad_note_tutorial_prompt(mask,usm_now_ns());
    }
 }
 if(!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>4||sy>4)return false;
 /* Original centered glyph run anchors and font geometry: preserve true proportions.
    The existing HUD projection fits x and y, thus new left position must use the
    same fitted width as the scaled glyphs, rather than stretching only the anchor. */
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 float f=header?1.88f:ok?2.00f:2.03f;
 /* Fit genuine centered line anchors to the larger panel; leave margin for long translations. */
 if(!ok){float originalWidth=2.f*fabsf(320.f-x);float available=header?430.f:418.f;
    if(originalWidth>1.f&&hx>.1f)f=fminf(f,available/(originalWidth*hx));}
 if(body){float top=tut_y(y),bottom=tut_ok_y(276.f)-7.f;float maxGlyph=fmaxf(0.f,bottom-top);
    if(maxGlyph<35.f)f=fminf(f,fmaxf(1.0f,maxGlyph/17.f));}
 float nx=320.f+(x-320.f)*f*hx;
 float ny=ok?tut_ok_y(y):tut_y(y);
 /* Original actual highlight rectangle is centered at 320.5,290.5;
    use the FEText anchor plus scaled glyph offset to center both axes. */
 if(ok){float ox=LDF32(ob+0x34),oy=LDF32(ob+0x38);if(!isfinite(ox)||!isfinite(oy))return false;
     nx=tut_x(320.5f)+(x-ox)*f*hx;ny=tut_ok_y(290.5f)+(y-oy)*f*hy;}
 if(header)ny+=8.f;
 STF32(sp+12,title_unx(nx));STF32(sp+16,title_uny(ny));
 STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool hlog,blog,olog;bool*log=header?&hlog:ok?&olog:&blog;
 if(!*log){*log=true;vlog("[TUTORIAL] %s text original render path\n",header?"header":ok?"ok":"body");}
 return true;
}
/* Mesh parts of the original OK panel: only if actual guest stack contains
   its precise return site, never alter unrelated world or HUD meshes. */
static bool tutorial_mesh_reflow(Ctx*c,uint32_t m){
 if(!tutorial_recent()||!title_mem(c->esp,0x120)||LD32(c->esp)!=0x615f9eu||!title_mem(m,64))return false;
 bool ok=false;for(unsigned i=4;i<0x120;i+=4)if(LD32(c->esp+i)==0x60d824u){ok=true;break;}
 if(!ok)return false;
 for(unsigned i=0;i<16;i++)if(!isfinite(LDF32(m+4*i)))return false;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 for(unsigned i=0;i<12;i+=4){STF32(m+4*i,LDF32(m+4*i)*1.30f/hx);STF32(m+4*(i+1),LDF32(m+4*(i+1))*2.12f/hy);}
 STF32(m+48,title_unx(tut_x(LDF32(m+48))));STF32(m+52,title_uny(tut_ok_y(LDF32(m+52))));
 static bool logged;if(!logged){logged=true;vlog("[TUTORIAL] original OK mesh reflow\n");}return true;
}
bool usm_tutorial_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!tutorial_recent())return false;
 if(!tutorial_ready(tutorial_actor)){*x=-32;*y=-32;return true;}
 uint32_t p=LD32(tutorial_actor+0x8c);float ox=LDF32(p+0x34),oy=LDF32(p+0x38);
 if(!isfinite(ox)||!isfinite(oy)||ox<0||ox>640||oy<0||oy>480)return false;
 float cx=tut_x(320.5f),cy=tut_ok_y(290.5f);
 if(fabsf(*x-cx)>82||fabsf(*y-cy)>36){*x=-32;*y=-32;return true;}
 if(!title_mem(0x96191cu,4))return false;uint32_t g=LD32(0x96191cu);if(!title_mem(g,0x120))return false;
 uint32_t w=LD32(g+0x118),height=LD32(g+0x11c);if(w<160||w>8192||height<120||height>8192)return false;
 *x=(int32_t)lroundf(ox*w/640.f);*y=(int32_t)lroundf(oy*height/480.f);return true;
}
'''
def transform(s):
 a='void f_594df0(Ctx* c) {';assert s.count(a)==1
 s=s.replace(a,'static bool tutorial_recent(void);\n'+a,1)
 a='&& !pcopt_live() && HUD_BB(h))';assert s.count(a)==1
 s=s.replace(a,'&& !pcopt_live() && !tutorial_recent() && HUD_BB(h))',1)
 a='void f_77afe0(Ctx*c){';assert s.count(a)==1
 s=s.replace(a,CODE+'\n'+a,1)
 a='changed=title_quad_reflow(c,q)||load_quad_reflow(c,q);';assert s.count(a)==1
 s=s.replace(a,'changed=title_quad_reflow(c,q)||load_quad_reflow(c,q)||tutorial_quad_reflow(c,q);',1)
 a='changed=title_text_reflow(c,sp)||profile_text_reflow(c,sp)||load_text_reflow(c,sp);';assert s.count(a)==1
 s=s.replace(a,'changed=title_text_reflow(c,sp)||profile_text_reflow(c,sp)||load_text_reflow(c,sp)||tutorial_text_reflow(c,sp);',1)
 a='void f_770360(Ctx* c) {';assert s.count(a)==1
 s=s.replace(a,'static bool title_mem(uint32_t a,size_t n);\nstatic bool tutorial_mesh_reflow(Ctx*c,uint32_t m);\n'+a,1)
 a='uint32_t sp = c->esp, ra = LD32(sp), mesh = LD32(sp + 4), m = LD32(sp + 8);';assert s.count(a)==1
 s=s.replace(a,a+'''
    if(ra==0x615f9eu&&title_mem(m,64)){
        uint32_t saved[16];for(unsigned i=0;i<16;i++)saved[i]=LD32(m+4*i);
        if(tutorial_mesh_reflow(c,m)){fo_770360(c);for(unsigned i=0;i<16;i++)ST32(m+4*i,saved[i]);return;}
    }
''',1)
 return s
def transform_user32(s):
 a='if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y)&&!usm_load_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);'
 assert s.count(a)==1
 return s.replace(a,'extern bool usm_tutorial_map_cursor(int32_t*,int32_t*);\n    if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_tutorial_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y)&&!usm_load_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);',1)

