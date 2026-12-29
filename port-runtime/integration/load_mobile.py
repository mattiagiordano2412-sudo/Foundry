"""Original Load Game 3-slot mobile reflow and genuine native touch.
Exact original FE class 8947a8 and Draw 613c10; no replacement save data.
Apply after title_mobile, profile_mobile, options_native.
"""
CODE=r'''
static uint32_t load_actor;static uint64_t load_seen;
static bool load_valid(uint32_t a){
 if(!title_mem(a,0x174)||LD32(a)!=0x8947a8u)return false;
 for(unsigned i=0;i<6;i++){uint32_t p=LD32(a+0xc4+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;}
 return true;
}
static bool load_recent(void){uint64_t t=usm_now_ns();return load_seen&&t>=load_seen&&t-load_seen<180000000ull&&load_valid(load_actor)&&(!title_recent()||usm_title_seen<=load_seen);}
static bool load_pointer_ready(uint32_t a){
 if(!load_valid(a)||LD8(a+0xe0))return false;
 uint32_t exit=LD32(a+0xb8);return title_mem(exit,0x2e)&&!LD8(exit+0x2d);
}
static void load_remember(uint32_t a){load_actor=a;load_seen=usm_now_ns();}
static float load_row_center(unsigned slot){return 120.f+132.f*slot;}
bool usm_load_defer_up(void){
 static uint64_t since;
 if(!load_recent()||!load_pointer_ready(load_actor)){since=0;return false;}
 uint32_t anim=LD32(load_actor+0xbc);
 if(!title_mem(anim,0x2e)||!LD8(anim+0x2d)){since=0;return false;}
 uint64_t now=usm_now_ns();if(!since)since=now;
 if(now<since||now-since>=1500000000ull){since=0;return false;}return true;
}
bool usm_load_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!load_recent())return false;
 if(!load_pointer_ready(load_actor)||*x<304||*x>=594||*y<54||*y>=450){*x=-32;*y=-32;return true;}
 unsigned slot=(unsigned)(*y-54)/132;
 if(LD8(load_actor+0x124+36*slot)){*x=-32;*y=-32;return true;}
 uint32_t p=LD32(load_actor+0xc4+8*slot);
 /* vtable+44 is 43a0d0, directly checks visibility bit 2 at +10. 
    For a missing primary only use the original visible paired line. */
 if(!(LD8(p+0x10)&4))p=LD32(load_actor+0xc8+8*slot);
 if(!(LD8(p+0x10)&4)){*x=-32;*y=-32;return true;}
 if(!title_mem(0x96191cu,4))return false;uint32_t g=LD32(0x96191cu);if(!title_mem(g,0x120))return false;
 uint32_t w=LD32(g+0x118),h=LD32(g+0x11c);
 if(w<160||w>8192||h<120||h>8192)return false;
 float tx=LDF32(p+0x34)+24.f,ty=LDF32(p+0x38);
 if(!isfinite(tx)||!isfinite(ty)||tx<0||tx>640||ty<0||ty>480)return false;
 *x=(int32_t)lroundf(tx*w/640.f);*y=(int32_t)lroundf(ty*h/480.f);return true;
}
static bool load_quad_reflow(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 /* In 613c10 the parent ESI is the actor; PanelQuad::Draw saves it at sp+12. */
 uint32_t a=LD32(c->esp+12),p=c->esi,caller=LD32(c->esp+16);
 if(!load_valid(a)||!title_mem(p,0x48))return false;
 if(caller!=0x613c7du&&caller!=0x613c97u&&caller!=0x613cafu)return false;load_remember(a);
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 float nl=0,nr=0,nt=0,nb=0;
 if(caller==0x613c7du&&title_panel_name(p,"mm_logo_medium")){
   float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f,w=fminf(250.f,305.f*(291.f/244.f)/d),h=w*d/(291.f/244.f);
   nl=150-w*.5f;nr=150+w*.5f;nt=240-h*.5f;nb=240+h*.5f;
 }else if(caller==0x613c97u&&p==LD32(a+0xa8)&&title_panel_name(p,"mm_textbox_frame")){nl=304;nr=594;nt=40;nb=468;}
 else if(caller==0x613c97u&&p==LD32(a+0xac)&&title_panel_name(p,"mm_textbox_gradient")){nl=311;nr=587;nt=47;nb=461;}
 else if(caller==0x613c97u&&p==LD32(a+0xb0)&&title_panel_name(p,"mm_textbox_outline")){nl=309;nr=589;nt=45;nb=463;}
 else if(caller==0x613cafu&&(p==LD32(a+0xa0)||p==LD32(a+0xa4))){
   if(LD16(a+0xdc)>=6)return false;bool inner=p==LD32(a+0xa0);float cy=load_row_center(LD16(a+0xdc)/2);
   nl=inner?310:307;nr=inner?588:591;nt=cy-(inner?48:51);nb=cy+(inner?48:51);
 }else return false;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));}
 return true;
}
static bool load_text_reflow(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||!title_mem(c->esi,0x68)||LD32(c->esi)!=0x879fe0u)return false;
 uint32_t caller=LD32(sp+68),saved=LD32(sp+48),a=0,p=c->esi;int row=-1;
 /* Original draw increments caller ESI across actual six text pointers. */
 if(caller==0x613cd7u){
  for(unsigned i=0;i<6;i++){uint32_t off=0xc4+4*i;if(saved<off)continue;uint32_t candidate=saved-off;if(load_valid(candidate)&&LD32(candidate+off)==p){a=candidate;row=(int)i;break;}}
  if(row<0)return false;
 }else if(caller==0x613cc0u&&load_valid(saved)&&LD32(saved+0xc0)==p)a=saved;
 else return false;
 load_remember(a);
 float rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32);
 if(!isfinite(rawx)||!isfinite(rawy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy))return false;
 float f=row<0?1.05f:(row%2?1.08f:1.26f),cy=row<0?25.f:load_row_center((unsigned)row/2)+(row%2?20.f:-20.f);
 STF32(sp+12,title_unx((row<0?320.f:329.f)+(x-rawx)*f));
 STF32(sp+16,title_uny(cy+(y-rawy)*f));STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool marked;if(!marked){marked=true;vlog("[LOAD] original 3 save-slot pairs reflowed (no names logged)\n");}
 return true;
}
'''
def transform(s):
    anchor='void f_594df0(Ctx* c) {'
    assert s.count(anchor)==1;s=s.replace(anchor,'static bool load_recent(void);\n'+anchor)
    anchor='&& !title_recent() && HUD_BB(h))'
    assert s.count(anchor)==1;s=s.replace(anchor,'&& !title_recent() && !load_recent() && HUD_BB(h))')
    anchor='void f_77afe0(Ctx*c){'
    assert s.count(anchor)==1;s=s.replace(anchor,CODE+'\n'+anchor)
    anchor='changed=title_quad_reflow(c,q);'
    assert s.count(anchor)==1;s=s.replace(anchor,'changed=title_quad_reflow(c,q)||load_quad_reflow(c,q);')
    anchor='changed=title_text_reflow(c,sp)||profile_text_reflow(c,sp);'
    assert s.count(anchor)==1;s=s.replace(anchor,'changed=title_text_reflow(c,sp)||profile_text_reflow(c,sp)||load_text_reflow(c,sp);')
    return s
def transform_user32(s):
    anchor='if(!key&&m.message==USM_WM_LBUTTONUP&&usm_title_defer_up())'
    assert s.count(anchor)==1;s=s.replace(anchor,'extern bool usm_load_defer_up(void);\n    if(!key&&m.message==USM_WM_LBUTTONUP&&(usm_title_defer_up()||usm_load_defer_up()))')
    anchor='if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);'
    assert s.count(anchor)==1;s=s.replace(anchor,'extern bool usm_load_map_cursor(int32_t*,int32_t*);\n    if(usm_pad_native_pointer_cursor(&x,&y)&&!usm_pc_options_map_cursor(&x,&y)&&!usm_profile_map_cursor(&x,&y)&&!usm_load_map_cursor(&x,&y))usm_title_map_cursor(&x,&y);')
    return s
