from pathlib import Path
import argparse, difflib, json, math

def patch_once(s,a,b):
    if s.count(a)!=1: raise RuntimeError(f'anchor expected exactly once: {a[:110]!r}, found {s.count(a)}')
    return s.replace(a,b,1)

H=r'''
/* R8: original loading-progress observation; render epochs keep a still loading
   image quiet even while the game thread blocks. No timer turns gameplay on. */
static _Atomic uint64_t r8_loading_epoch,r8_loading_seen;
static _Atomic bool r8_loading,r8_press_start;
static _Atomic uint64_t r8_press_until;
bool usm_loading_active(void){return atomic_load(&r8_loading);}
bool usm_press_start_active(void){return atomic_load(&r8_press_start);}
bool usm_press_start_request(void){
 if(!usm_press_start_active())return false;
 uint64_t now=usm_now_ns(),until=atomic_load(&r8_press_until);
 if(!now||now<until)return false;
 return atomic_compare_exchange_strong(&r8_press_until,&until,now+250000000ull);
}
bool usm_press_start_keyboard(void){
 uint64_t now=usm_now_ns(),until=atomic_load(&r8_press_until);
 return usm_press_start_active()&&now&&now<until;
}
static void r8_press_start_clear(void){atomic_store(&r8_press_start,false);atomic_store(&r8_press_until,0);}
static void r8_press_start_mark(void){
 atomic_store(&r8_loading_seen,usm_now_ns());atomic_fetch_add(&r8_loading_epoch,1);
 if(!atomic_exchange(&r8_press_start,true))atomic_store(&r8_press_until,0);
 atomic_store(&r8_loading,false);
}
uint64_t usm_loading_frame_begin(void){return atomic_load(&r8_loading_epoch);}
void usm_loading_frame_end(uint64_t e){
 if(e==atomic_load(&r8_loading_epoch)){atomic_store(&r8_loading,false);r8_press_start_clear();}
}
static void r8_loading_backdrop_mark(void){
 atomic_store(&r8_loading_seen,usm_now_ns());atomic_fetch_add(&r8_loading_epoch,1);
 if(!usm_press_start_active())atomic_store(&r8_loading,true);
}
static void r8_loading_mark(void){
 atomic_store(&r8_loading_seen,usm_now_ns());atomic_fetch_add(&r8_loading_epoch,1);
 atomic_store(&r8_loading,true);r8_press_start_clear();
}
static void r8_loading_direct_clear(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&r8_loading_seen);
 if(t&&n>=t&&n-t>300000000ull){atomic_store(&r8_loading,false);r8_press_start_clear();}
}
static unsigned r8_loading_text(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||LD32(sp+68)!=0x60c37bu)return false;
 /* At 617643 the saved caller ESI sits at NGL stack +48: the loading
    actor from 60c370. The two exact setup routines write phase +0xd
    (643297=0 for loading, 60c41d=1 for Press Start), independent of language. */
 uint32_t a=LD32(sp+48);
 if(!title_mem(a,0xe)||LD32(a+4)!=c->esi||!title_panel_name(LD32(a+8),"loading_bkg"))return false;
 uint8_t phase=LD8(a+0xd);
 if(phase==0){r8_loading_mark();return true;}
 if(phase==1){r8_press_start_mark();return 2;}
 return false;
}
'''
EDGE=r'''
/* Only the original loading composite, with its central logo at original
   aspect. Edge scenery occupies the outer 18% on each side of the observed
   loading artwork; reflected repeat tiles never sample the logo/characters. */
static bool r8_loading_extend(Ctx*c,const Hud*h,uint32_t q,float l,float r,float t,float b){
 if(h->sx>=.999f||h->sy<.999f||r-l<630||r-l>650||b-t<470||b-t>490)return false;
 float ul[4],ur[4];
 for(unsigned i=0;i<4;i++){
   float yy=LDF32(q+20*i+4);bool foundl=false,foundr=false;
   for(unsigned j=0;j<4;j++)if(LDF32(q+20*j+4)==yy){
     float xx=LDF32(q+20*j),u=LDF32(q+20*j+8);
     if(!isfinite(u)||fabsf(u)>4)return false;
     if(xx==l){ul[i]=u;foundl=true;}if(xx==r){ur[i]=u;foundr=true;}
   }
   if(!foundl||!foundr||fabsf(ur[i]-ul[i])<.01f)return false;
 }
 uint32_t tmp=scratch_quad(),sp=c->esp;
 if(!tmp||tmp==q)return false;
 const float strip=(r-l)*.18f;
 for(unsigned side=0;side<2;side++){
   float inner=side?r:l,outer=side?UnX(h,640.f):UnX(h,0.f);
   for(unsigned n=0;n<16;n++){
     float rem=side?outer-inner:inner-outer;if(rem<=.05f)break;
     float delta=fminf(rem,strip),next=inner+(side?delta:-delta),a=n%2?.18f:0.f;
     float e=a+(n%2?-1.f:1.f)*delta/(r-l);
     for(unsigned j=0;j<0x64;j+=4)ST32(tmp+j,LD32(q+j));
     for(unsigned i=0;i<4;i++){
       bool left=LDF32(q+20*i)==l;bool near=side?left:!left;
       float frac=near?a:e;if(side)frac=1.f-frac;
       STF32(tmp+20*i,near?inner:next);
       STF32(tmp+20*i+8,ul[i]+(ur[i]-ul[i])*frac);
     }
     add_quad_orig(c,tmp);c->esp=sp;inner=next;
   }
 }
 return true;
}
'''
MINI=r'''
/* The original small tutorial class has no exposed mode flag. Validate its
   actual constructor-bound panel pointers before transforming any render. */
typedef struct {float cx,bot,f;bool valid;} R8Mini;
static _Atomic uint64_t r8_mini_seen;
static _Atomic int r8_mini_left_milli;
static uint32_t r8_mini_actor;static R8Mini r8_mini_fit;
bool usm_mini_hint_active(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&r8_mini_seen);return t&&n>=t&&n-t<450000000ull;
}
float usm_mini_hint_left(void){return (float)atomic_load(&r8_mini_left_milli)/1000.f;}
static bool r8_mini_valid(uint32_t a){
 if(!title_mem(a,0xb7)||!LD32(a+4))return false;
 return title_panel_name(LD32(a+8),"tb_small_back_01")&&
 title_panel_name(LD32(a+0xc),"tb_small_back_02")&&
 title_panel_name(LD32(a+0x10),"tb_detail_01")&&
 title_panel_name(LD32(a+0x9c),"tb_small_gradient_text")&&
 title_panel_name(LD32(a+0xa0),"tb_small_gradient_hints")&&
 title_panel_name(LD32(a+0xa4),"tb_small_gradient_reward")&&title_mem(LD32(a+0xa8),0x68);
}
static bool r8_mini_measure(uint32_t a,R8Mini*out){
 uint32_t type=LD32(a+0xb0),p=LD32(a+(type==1?0xa0:type==2?0xa4:0x9c));
 if(!title_mem(p,0x78))return false;
 uint32_t q=p+0x14;float l=INFINITY,r=-INFINITY,t=INFINITY,b=-INFINITY;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
   if(!isfinite(x)||!isfinite(y)||fabsf(x)>1000||fabsf(y)>1000)return false;
   l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<60||r-l>620||b-t<20||b-t>230)return false;
 Hud h;if(!hud_get(&h))return false;
 float f=fminf(1.32f,fminf(276.f/((r-l)*h.sx),104.f/((b-t)*h.sy)));
 if(!isfinite(f)||f<.65f)return false;
 *out=(R8Mini){(l+r)*.5f,b,f,true};
 atomic_store(&r8_mini_left_milli,(int)lroundf((320.f-(r-l)*f*h.sx*.5f-25.f)*1000.f/640.f));
 return true;
}
static float r8_mini_x(float x,const R8Mini*i){Hud h;return hud_get(&h)?title_unx(320.f+(x-i->cx)*i->f*h.sx):x;}
static float r8_mini_y(float y,const R8Mini*i){Hud h;return hud_get(&h)?title_uny(440.f+(y-i->bot)*i->f*h.sy):y;}
static bool r8_mini_quad(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t a=LD32(c->esp+12),ra=LD32(c->esp+16),p=c->esi,offset=0;
 switch(ra){case 0x60d1a1u:offset=8;break;case 0x60d1a9u:offset=0xc;break;
 case 0x60d1b3u:offset=0x14;break;case 0x60d1bbu:offset=0x10;break;
 case 0x60d1dau:offset=0xa4;break;
 case 0x60d1e7u:if(!r8_mini_valid(a))return false;offset=LD32(a+0xb0)==1?0xa0:0x9c;break;
 default:return false;}
 if(!r8_mini_valid(a)||p!=LD32(a+offset))return false;
 R8Mini f;if(!r8_mini_measure(a,&f))return false;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;}
 r8_mini_actor=a;r8_mini_fit=f;atomic_store(&r8_mini_seen,usm_now_ns());
 for(unsigned i=0;i<4;i++){STF32(q+20*i,r8_mini_x(LDF32(q+20*i),&f));STF32(q+20*i+4,r8_mini_y(LDF32(q+20*i+4),&f));}
 static bool once;if(!once){once=true;vlog("[R8] original mini tutorial reflow, scale %.2f\n",(double)f.f);}
 return true;
}
static bool r8_mini_text(Ctx*c,uint32_t sp){
 if(!usm_mini_hint_active()||!r8_mini_fit.valid||!r8_mini_valid(r8_mini_actor)||!title_mem(sp,36))return false;
 uint32_t ra=LD32(sp);bool match=ra==0x61774au&&title_mem(sp,72)&&LD32(sp+68)==0x60d435u&&c->esi==LD32(r8_mini_actor+0xa8);
 if(ra==0x617bd8u&&title_mem(sp,0x100))for(unsigned i=36;i<0x100;i+=4)if(LD32(sp+i)==0x60d435u){match=true;break;}
 if(!match)return false;
 float x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32),f=r8_mini_fit.f;
 if(!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0)return false;
 STF32(sp+12,r8_mini_x(x,&r8_mini_fit));STF32(sp+16,r8_mini_y(y,&r8_mini_fit));
 STF32(sp+28,sx*f);STF32(sp+32,sy*f);return true;
}
'''
def hud(s):
    # Atomic behavior, helper declaration after title helper definitions; direct clear forward declaration.
    s=patch_once(s,'static void usm_touch_mark_direct_menu(void){','static void r8_loading_direct_clear(void);\nstatic void usm_touch_mark_direct_menu(void){\n r8_loading_direct_clear();')
    s=patch_once(s,'static bool title_quad_reflow(Ctx*c,uint32_t q){',H+'\n'+ 'static bool title_quad_reflow(Ctx*c,uint32_t q){')
    s=patch_once(s,' title_remember(a);\n float l=LDF32(q)',' title_remember(a);\n /* Full-width background animation only. Never stretch the foreground logo or characters. */\n if(caller==0x6139f8u&&hp_name_prefix(p,"mm_bkg_")){for(unsigned i=0;i<4;i++){STF32(q+20*i,title_unx(LDF32(q+20*i)));STF32(q+20*i+4,title_uny(LDF32(q+20*i+4)));}return true;}\n float l=LDF32(q)')
    s=patch_once(s,'static void title_original_77afe0(Ctx* c) {',EDGE+'\nstatic void title_original_77afe0(Ctx* c) {')
    s=patch_once(s,'            side_bars(c, &h, z);\n            c->esp = sp;','            if(!(ra==0x6160ccu&&title_panel_name(c->esi,"loading_bkg")&&r8_loading_extend(c,&h,q,left,right,top,bottom)))side_bars(c,&h,z);\n            c->esp = sp;')
    # Do not suppress offscreen art without exact confirmed identity. Log only
    # candidate aperture and art pointer for the host's next genuine trace.
    s=patch_once(s,'    uint32_t m = LD32(info);\n    float save[16];','    uint32_t m = LD32(info);\n    if(tutorial_recent()&&title_mem(panel,0x68)&&title_mem(m,64)){float w=LDF32(panel+0x44),hh=LDF32(panel+0x48),cx=LDF32(m+48),ax=LDF32(m),ay=LDF32(m+16);float extent=.5f*(fabsf(ax)*w+fabsf(ay)*hh);if(isfinite(extent)&&isfinite(cx)&&w>0&&w<2000&&hh>0&&hh<2000&&(cx+extent<-2.f||cx-extent>642.f)){static unsigned n;if(n++<16){uint32_t art=0,comp=LD32(panel+0x60);for(unsigned i=0;i<32&&title_mem(comp,0x2c);i++,comp=LD32(comp+4))if(LD32(comp)==COMIC_TEX_VT){art=LD32(comp+0x28);break;}vlog("[R8] outgoing comic candidate panel=%08x art=%08x raw x %.1f..%.1f, w %.1f h %.1f\\n",panel,art,(double)(cx-extent),(double)(cx+extent),(double)w,(double)hh);}}}\n    float save[16];')
    s=patch_once(s,'void f_77afe0(Ctx*c){',MINI+'\nvoid f_77afe0(Ctx*c){\n if(title_mem(c->esp,20)&&LD32(c->esp)==0x6160ccu){if(title_panel_name(c->esi,"loading_bkg"))r8_loading_backdrop_mark();else if(title_panel_name(c->esi,"mm_loading_bar_gauge")&&!usm_press_start_active())r8_loading_mark();}')
    s=patch_once(s,'changed=pause_quad_reflow(c,q)||','changed=r8_mini_quad(c,q)||pause_quad_reflow(c,q)||')
    s=patch_once(s,'uint32_t sp=c->esp,save[4];bool changed=false;','uint32_t sp=c->esp,save[4],original_text=0;bool changed=false,text_changed=false;')
    s=patch_once(s,'changed=pause_text_reflow(c,sp)||','unsigned phase=r8_loading_text(c,sp);if(phase==2){static uint32_t prompt;static char last_lang;extern char g_lang_letter;char lang=g_lang_letter;const char*localized=lang==\x27f\x27?"TOUCHEZ POUR JOUER":lang==\x27g\x27?"ZUM STARTEN TIPPEN":lang==\x27s\x27?"TOCA PARA EMPEZAR":lang==\x27i\x27?"TOCCA PER INIZIARE":"TAP TO START";if(!prompt){void*p=guest_alloc(32);if(p)prompt=GA(p);}if(prompt){if(last_lang!=lang){memset(H(prompt),0,32);memcpy(H(prompt),localized,strlen(localized)+1);last_lang=lang;}original_text=LD32(sp+8);float oldw=frontend_run_width(sp);ST32(sp+8,prompt);float neww=frontend_run_width(sp);if(oldw>0&&neww>0){float f=fminf(1.f,oldw*1.35f/neww),x=LDF32(sp+12);STF32(sp+28,LDF32(sp+28)*f);STF32(sp+32,LDF32(sp+32)*f);STF32(sp+12,fmaxf(20.f,fminf(620.f-neww*f,x+(oldw-neww*f)*.5f)));}text_changed=true;}}changed=text_changed||r8_mini_text(c,sp)||pause_text_reflow(c,sp)||')
    s=patch_once(s,' title_original_779c40(c);\n if(changed)',' title_original_779c40(c);\n if(text_changed)ST32(sp+8,original_text);\n if(changed)')
    return s

def fps(s):
    s=patch_once(s,'extern bool usm_touch_take_menu(void);','extern bool usm_touch_take_menu(void);\nextern uint64_t usm_loading_frame_begin(void);\nextern void usm_loading_frame_end(uint64_t);')
    s=patch_once(s,'    fo_73ea70(c);\n    usm_pad_context_scene','    /* 73ea86 checks this flag before the alternate no-world-render return.\n       Only the normal path reaches actual D3D Present at 73eb28. */\n    bool normal_world_render=!LD8(0x96f7c0u);\n    uint64_t loading_epoch=usm_loading_frame_begin();\n    fo_73ea70(c);\n    if(normal_world_render)usm_loading_frame_end(loading_epoch);\n    usm_pad_context_scene')
    return s
def touch(s):
    s=patch_once(s,'extern bool usm_direct_menu_active(void);','extern bool usm_direct_menu_active(void);\nextern bool usm_tutorial_pointer_active(void);\nextern bool usm_loading_active(void);\nextern bool usm_press_start_active(void);\nextern bool usm_press_start_request(void);\nextern bool usm_mini_hint_active(void);\nextern float usm_mini_hint_left(void);')
    s=patch_once(s,'BOOL menuShown,directUI;','BOOL menuShown,directUI,loadingUI,modalUI,startUI;')
    s=patch_once(s,'keyCount=0;\n if(CGRectIsEmpty(b))return;','keyCount=0;\n if(loadingUI||modalUI||startUI||(contextMode==USM_TOUCH_NATIVE_MENU&&directUI&&!toolsOpen))return;\n if(CGRectIsEmpty(b))return;')
    s=patch_once(s,' BOOL direct=c==USM_TOUCH_NATIVE_MENU&&usm_direct_menu_active();',' BOOL loading=usm_loading_active(),modal=usm_tutorial_pointer_active(),start=usm_press_start_active();\n BOOL direct=c==USM_TOUCH_NATIVE_MENU&&(usm_direct_menu_active()||modal);')
    s=patch_once(s,' if(m!=menuShown||c!=contextMode){\n  menuShown=m;contextMode=c;directUI=direct;',' if(m!=menuShown||c!=contextMode||loading!=loadingUI||modal!=modalUI||start!=startUI){\n  menuShown=m;contextMode=c;directUI=direct;loadingUI=loading;modalUI=modal;startUI=start;')
    s=patch_once(s,' [self setNeedsDisplay];\n}\n- (void)syncMenuMode',' [self setNeedsDisplay];\n}\n- (void)syncMenuMode')
    s=patch_once(s,'RoleEscape,RoleButton,','RoleStart,RoleEscape,RoleButton,')
    s=patch_once(s,'(void)ev;[self syncMenuMode];for(UITouch *touch in touches){CGPoint p=','(void)ev;[self syncMenuMode];if(loadingUI)return;for(UITouch *touch in touches){CGPoint p=')
    s=patch_once(s,'  if(menuShown){if(CGRectContainsPoint([self menuCanvas],p))','  if(startUI){v.role=RoleStart;v.anchor=p;[tokens setObject:v forKey:touch];continue;}\n  if(menuShown){if(CGRectContainsPoint([self menuCanvas],p))')
    s=patch_once(s,'if(!v||v.role==RoleButton||','if(!v||v.role==RoleStart||v.role==RoleButton||')
    s=patch_once(s,'  if(v.role==RoleCamera)usm_pad_camera_end(v.ident,commit);','  if(v.role==RoleStart&&commit&&startUI){CGPoint p=[touch locationInView:self];if(hypot(p.x-v.anchor.x,p.y-v.anchor.y)<30)usm_press_start_request();}\n  if(v.role==RoleCamera)usm_pad_camera_end(v.ident,commit);')
    s=patch_once(s,' (void)rect;if(menuShown)return;',' (void)rect;if(menuShown||loadingUI||modalUI||startUI||(contextMode==USM_TOUCH_NATIVE_MENU&&directUI&&!toolsOpen))return;')
    s=patch_once(s,' CGRect ring=CGRectMake(moveAnchor.x-radius,moveAnchor.y-radius,2*radius,2*radius);[self circle:ring active:NO];\n  CGFloat k=radius*.38;CGPoint pnt=CGPointMake(moveAnchor.x+moveKnob.x*radius*.75,moveAnchor.y-moveKnob.y*radius*.75);',' CGPoint inkAnchor=moveAnchor;\n  if(usm_mini_hint_active()){CGFloat edge=self.bounds.origin.x+self.bounds.size.width*usm_mini_hint_left();CGRect safe=UIEdgeInsetsInsetRect(self.bounds,self.safeAreaInsets);inkAnchor.x=MAX(CGRectGetMinX(safe)+radius+2,MIN(inkAnchor.x,edge-radius-8));}\n  CGRect ring=CGRectMake(inkAnchor.x-radius,inkAnchor.y-radius,2*radius,2*radius);[self circle:ring active:NO];\n  CGFloat k=radius*.38;CGPoint pnt=CGPointMake(inkAnchor.x+moveKnob.x*radius*.75,inkAnchor.y-moveKnob.y*radius*.75);')
    # Verified menus are clean. The raw drawer remains available only on unknown menus.
    return s

def input_keyboard(s):
    s=patch_once(s,'    KEY(K_ESC, g_buttons & HidNpadButton_Plus);','    KEY(K_ESC, g_buttons & HidNpadButton_Plus);\n    /* Only the original loading phase=1 produces this one keyboard activation. */\n    extern bool usm_press_start_keyboard(void);\n    KEY(K_SPACE, usm_press_start_keyboard());')
    return s
def main():
 ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);ap.add_argument('output',type=Path);ns=ap.parse_args()
 src=ns.source.resolve();out=ns.output.resolve();assert src!=out and src not in out.parents, 'do not alter checkout'
 files={'ios-runtime-draft/hud_fix.c':hud,'ios-runtime-draft/fps60.c':fps,'port-input/USMTouchView.m':touch,'ios-runtime-draft/input.c':input_keyboard}
 patch=[]
 for name,fn in files.items():
  orig=(src/name).read_text();new=fn(orig);p=out/name;p.parent.mkdir(parents=True,exist_ok=True);p.write_text(new)
  patch.extend(difflib.unified_diff(orig.splitlines(True),new.splitlines(True),fromfile='a/'+name,tofile='b/'+name))
 (out/'r8-mobile.patch').write_text(''.join(patch))
 print('generated',len(files),'source files, patch bytes',(out/'r8-mobile.patch').stat().st_size)
if __name__=='__main__':main()

