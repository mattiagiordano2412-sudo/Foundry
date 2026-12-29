"""Real native original hint-popup mobile scaling and direct OK touch.
Verified owner executable type/class, exact 60d72e matrix and 60dcb0 mouse handler.
Apply after title/profile/load/options and frontend menu context. No guest code or art changes.
"""
CODE=r'''
static uint32_t tutorial_actor;
static uint64_t tutorial_seen;
static _Atomic uint64_t tutorial_public_seen;
static bool tutorial_valid(uint32_t a){
 if(!title_mem(a,0x10a)||LD32(a)!=0x893e78u||LD8(a+0x99)||LD8(a+0xa0))return false;
 unsigned type=LD32(a+0x9c),offset=type==1?0x48:type==2?0x3c:type==3?0x40:type==4?0x44:0x4c;
 uint32_t ok=LD32(a+0x8c),panel=LD32(a+offset);
 return title_mem(ok,0x68)&&LD32(ok)==0x879fe0u&&title_panel_name(panel,"tb_big_gradient_hints");
}
static void tutorial_gate_log(uint32_t a,const char*stage){
 if(!title_mem(a,0x10a)||LD32(a)!=0x893e78u){vlog("[TUTORIALGATE] %s actor=%08x not class\n",stage,a);return;}
 uint32_t type=LD32(a+0x9c),off=type==1?0x48:type==2?0x3c:type==3?0x40:type==4?0x44:0x4c;
 uint32_t panel=LD32(a+off),ok=LD32(a+0x8c);
 vlog("[TUTORIALGATE] %s actor=%08x type=%u yes/no=%u scroll=%u hint=%u okvt=%08x valid=%u\n",stage,a,type,LD8(a+0x99),LD8(a+0xa0),(unsigned)title_panel_name(panel,"tb_big_gradient_hints"),title_mem(ok,4)?LD32(ok):0,(unsigned)tutorial_valid(a));
}
static void tutorial_quad_gate(Ctx*c){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||LD32(c->esp+16)!=0x60d759u)return;
 static bool once;if(!once){once=true;tutorial_gate_log(LD32(c->esp+12),"quad");}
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
static const float tutorial_scale_x=1.85f,tutorial_scale_y=1.65f;
static bool tutorial_matrix(Ctx*c,uint32_t m){
 if(!title_mem(c->esp,8)||LD32(c->esp)!=0x60d72eu||!title_mem(m,64))return false;
 static bool once;if(!once){once=true;tutorial_gate_log(c->esi,"matrix");}
 if(!tutorial_valid(c->esi))return false;
 for(unsigned i=0;i<16;i++)if(!isfinite(LDF32(m+4*i)))return false;
 tutorial_actor=c->esi;tutorial_seen=usm_now_ns();atomic_store(&tutorial_public_seen,tutorial_seen);
 usm_touch_mark_native_menu();
 /* The original popup's dedicated 640x480 UI projection is centered at clip origin.
    Scale its rows together so original background, mesh button and text all move as one.
    Original general-purpose HUD squeeze still applies; no world- or camera-matrix change. */
 for(unsigned i=0;i<16;i+=4){STF32(m+4*i,LDF32(m+4*i)*tutorial_scale_x);STF32(m+4*(i+1),LDF32(m+4*(i+1))*tutorial_scale_y);}
 static bool logged;if(!logged){logged=true;uint32_t p=LD32(tutorial_actor+0x8c);vlog("[TUTORIAL] original single-OK hint layout x=%.2f y=%.2f anchor=%.2f,%.2f\n",(double)tutorial_scale_x,(double)tutorial_scale_y,(double)LDF32(p+0x34),(double)LDF32(p+0x38));}
 return true;
}
bool usm_tutorial_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!tutorial_recent())return false;
 if(!tutorial_ready(tutorial_actor)){*x=-32;*y=-32;return true;}
 uint32_t p=LD32(tutorial_actor+0x8c);float ox=LDF32(p+0x34),oy=LDF32(p+0x38);
 if(!isfinite(ox)||!isfinite(oy)||ox<0||ox>640||oy<0||oy>480)return false;
 Hud h;float sx=1,sy=1;if(hud_get(&h)){sx=h.sx;sy=h.sy;}
 float cx=320+(ox-320)*tutorial_scale_x*sx,cy=240+(oy-240)*tutorial_scale_y*sy;
 float halfw=fmaxf(54,65*tutorial_scale_x*sx),halfh=fmaxf(32,18*tutorial_scale_y*sy);
 if(fabsf(*x-cx)>halfw||fabsf(*y-cy)>halfh){*x=-32;*y=-32;return true;}
 if(!title_mem(0x96191cu,4))return false;uint32_t g=LD32(0x96191cu);if(!title_mem(g,0x120))return false;
 uint32_t w=LD32(g+0x118),height=LD32(g+0x11c);if(w<160||w>8192||height<120||height>8192)return false;
 /* Original 60dcb0 -> 581cd0 hit test against live visible OK object. */
 *x=(int32_t)lroundf(ox*w/640.f);*y=(int32_t)lroundf(oy*height/480.f);return true;
}
'''
def transform(s):
 a='void f_76b8c0(Ctx* c) {'
 assert s.count(a)==1
 s=s.replace(a,'static bool tutorial_matrix(Ctx*c,uint32_t m);\n'+a,1)
 a='uint32_t m = ARG(1), ra = LD32(c->esp);'
 assert s.count(a)==1
 s=s.replace(a,a+'''
    if(ra==0x60d72eu&&m){
        uint32_t saved[16];for(unsigned i=0;i<16;i++)saved[i]=LD32(m+4*i);
        if(tutorial_matrix(c,m)){fo_76b8c0(c);for(unsigned i=0;i<16;i++)ST32(m+4*i,saved[i]);return;}
    }
''',1)
 a='void f_594df0(Ctx* c) {'
 assert s.count(a)==1
 s=s.replace(a,'static bool tutorial_recent(void);\n'+a,1)
 a='&& !pcopt_live() && HUD_BB(h))'
 assert s.count(a)==1
 s=s.replace(a,'&& !pcopt_live() && !tutorial_recent() && HUD_BB(h))',1)
 a='void f_77afe0(Ctx*c){';assert s.count(a)==1
 s=s.replace(a,'static void tutorial_quad_gate(Ctx*c);\n'+a+'\n tutorial_quad_gate(c);',1)
 return s+'\n'+CODE
def transform_user32(s):
 a='if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y)&&!usm_load_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);'
 assert s.count(a)==1
 return s.replace(a,'extern bool usm_tutorial_map_cursor(int32_t*,int32_t*);\n    if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_tutorial_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y)&&!usm_load_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);',1)
