"""Recovered source-only transforms from actual HD first-fight/city QA. Apply after original pause_mobile transform.
Real city footer pulse and 8-row layout verified. Ninth row and final merged fight footer remain unverified.
No global text rewrite; preserve original footer label until native text path is verified."""
def once(s,a,b):
 assert s.count(a)==1,(a,s.count(a));return s.replace(a,b)

def transform_scope(s):
 s=once(s,'if(!title_mem(a,0x100)||LD32(a)!=0x893f38u||LD8(a+0xf8)||LD32(a+0xfc)!=1u)return false;','if(!title_mem(a,0x100)||LD32(a)!=0x893f38u||LD8(a+0xf8)||LD32(a+0xfc)>1u)return false;')
 a='for(unsigned i=0;i<8;i++){uint32_t p=LD32(a+0x78+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;float x=LDF32(p+0x34),y=LDF32(p+0x38);if(!isfinite(x)||!isfinite(y)||fabsf(x-590.f)>1.f||fabsf(y-(176.67f+24.f*i))>1.f)return false;}\n uint32_t p=LD32(a+0x98);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u||(LD8(p+0x10)&4))return false;'
 b='float prev=0;unsigned count=9-LD32(a+0xfc);for(unsigned i=0;i<count;i++){uint32_t p=LD32(a+0x78+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;float x=LDF32(p+0x34),y=LDF32(p+0x38);if(!isfinite(x)||!isfinite(y)||x<540.f||x>640.f||y<130.f||y>420.f||(i&&(y-prev<12.f||y-prev>36.f)))return false;prev=y;}'
 s=once(s,a,b)
 a='static void pause_cell(unsigned i,float*x,float*y){*x=397.f+156.f*(i/4);*y=182.f+70.f*(i%4);}'
 b='static unsigned pause_rows(void){return pause_actor&&title_mem(pause_actor,0x100)&&LD32(pause_actor+0xfc)==0?9:8;}\nstatic void pause_cell(unsigned i,float*x,float*y){if(pause_rows()==9){*x=365.f+108.f*(i/3);*y=177.f+85.f*(i%3);}else{*x=397.f+156.f*(i/4);*y=166.f+66.f*(i%4);}}'
 s=once(s,a,b)
 a='else if(ra==0x61c416u&&p==LD32(a+0x70)&&title_panel_name(p,"pm_splash_back_04"))left=true;'
 s=once(s,a,a+'\n else if(ra==0x61c40cu&&p==LD32(a+0x74)&&title_panel_name(p,"pm_splash_back_venom"))left=true;')
 a='unsigned i=LD32(a+0xb0);if(i>=8)return false;float cx,cy;pause_cell(i,&cx,&cy);float dx=ra==0x61c450u?74:72,dy=ra==0x61c450u?29:26;'
 b='unsigned i=LD32(a+0xb0);if(i>=9-LD32(a+0xfc))return false;pause_actor=a;float cx,cy;pause_cell(i,&cx,&cy);float dx=pause_rows()==9?(ra==0x61c450u?51:49):(ra==0x61c450u?74:72),dy=pause_rows()==9?(ra==0x61c450u?36:33):(ra==0x61c450u?29:26);'
 s=once(s,a,b)
 s=once(s,'for(int j=0;j<8;j++)if(p==LD32(pause_actor+0x78+4*j))','for(unsigned j=0;j<pause_rows();j++)if(p==LD32(pause_actor+0x78+4*j))')
 s=once(s,'float f=fminf(1.85f,142.f/(w*hx));','float f=fminf(1.85f,(pause_rows()==9?98.f:142.f)/(w*hx));')
 s=once(s,'for(unsigned i=0;i<8&&i<9-LD32(pause_actor+0xfc);i++)','for(unsigned i=0;i<pause_rows();i++)')
 s=once(s,'if(fabsf(*x-cx)<76&&fabsf(*y-cy)<33)','if(fabsf(*x-cx)<(pause_rows()==9?53:76)&&fabsf(*y-cy)<(pause_rows()==9?40:33))')
 # Old native rectangle reinterpreted, then removed because it failed actual click action.
 a='if(tx<0&&*x>=170&&*x<=470&&*y>=430&&*y<480){'
 i=s.index(a,s.index('bool usm_pause_map_cursor'));j=s.index('\n',i);s=s[:i]+s[j:]
 return s

def transform_hud(s):
 s=transform_scope(s)
 s=once(s,'static bool pause_recent(void){uint64_t t=usm_now_ns();return pause_seen&&t>=pause_seen&&t-pause_seen<180000000ull&&pause_valid(pause_actor);}','static bool pause_recent(void){uint64_t t=usm_now_ns();return pause_seen&&t>=pause_seen&&t-pause_seen<180000000ull&&pause_valid(pause_actor)&&(LD8(pause_actor+0x28)&0x80);}')
 s=once(s,'static void usm_touch_mark_direct_menu(void){\n r8_loading_direct_clear();','static void usm_touch_mark_direct_menu(void){\n usm_pad_pause_resume_clear();r8_loading_direct_clear();')
 s=once(s,'pause_actor=a;pause_seen=usm_now_ns();usm_pad_tutorial_forget();usm_touch_mark_direct_menu();','pause_actor=a;pause_seen=usm_now_ns();usm_pad_tutorial_forget();r8_loading_direct_clear();usm_touch_mark_native_menu();atomic_store(&usm_direct_menu_seen,usm_now_ns());')
 a='static bool pause_quad_reflow(Ctx*c,uint32_t q){'
 b='''static bool pause_resume_live;
static uint32_t pause_resume_common(void){
 if(!pause_recent()||!title_mem(pause_actor+0xac,4))return 0;
 uint32_t a=LD32(pause_actor+0xac);if(!title_mem(a,0x34))return 0;
 uint32_t common=LD32(a+0x30);return title_mem(common,0x2a)?common:0;
}
static void pause_resume_invalidate(void){
 if(!pause_resume_live)return;
 if(!title_mem(pause_actor,0x100)||LD32(pause_actor)!=0x893f38u||!(LD8(pause_actor+0x28)&0x80)||LD8(pause_actor+0xf8)||
 (title_mem(0x965c21u,1)&&LD8(0x965c21u))){usm_pad_pause_resume_clear();pause_resume_live=false;}
}
static bool pause_resume_quad(Ctx*c,uint32_t q){
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t common=pause_resume_common(),p=c->esi,ra=LD32(sp+16);
 if(!common||LD32(sp+12)!=common)return false;
 bool outer=ra==0x61c4edu&&p==LD32(common+0x18)&&title_panel_name(p,"pm_nav_bar_01");
 bool inner=ra==0x61c4fbu&&p==LD32(common+0x1c)&&title_panel_name(p,"pm_nav_bar_02");
 if(!outer&&!inner)return false;
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>1000||fabsf(y)>1000)return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 // Exact single full-width original footer box, no effect on a different child.
 if(r-l<500.f||r-l>640.f||b-t<2.f||b-t>60.f||t<380.f||b>480.f)return false;
 pause_fit_quad(q,l,t,r,b,outer?24.f:28.f,outer?410.f:414.f,outer?616.f:612.f,outer?478.f:474.f,1,1);
 if(inner){pause_resume_live=true;usm_pad_pause_resume_seen(pause_actor,usm_now_ns());}
 return true;
}
'''+a
 s=once(s,a,b)
 s=once(s,'void f_77afe0(Ctx*c){\n panel_mini_quad(c);','void f_77afe0(Ctx*c){\n pause_resume_invalidate();panel_mini_quad(c);')
 s=once(s,'changed=r8_mini_quad(c,q)||pause_quad_reflow(c,q)||','changed=pause_resume_quad(c,q)||r8_mini_quad(c,q)||pause_quad_reflow(c,q)||')
 return s

def transform_header(s):
 return once(s,'bool usm_pad_native_pointer_enabled(void);','bool usm_pad_native_pointer_enabled(void);\nvoid usm_pad_pause_resume_seen(uint64_t actor,uint64_t now);\nvoid usm_pad_pause_resume_clear(void);')

def transform_pad(s):
 s=once(s,'static int hero_slot=-1;','''static int hero_slot=-1;
static uint64_t pause_resume_actor,pause_resume_seen,pause_resume_owner,pause_resume_touch_actor,pause_resume_down;
static bool pause_resume_dragged;
static void pause_resume_cancel_locked(void){pause_resume_owner=pause_resume_touch_actor=pause_resume_down=0;pause_resume_dragged=false;}
static void pause_resume_clear_locked(void){pause_resume_cancel_locked();pause_resume_actor=pause_resume_seen=0;}
static bool pause_resume_hit(float x,float y){return usm_native_norm(x,y)&&x>=24.f/640.f&&x<=616.f/640.f&&y>=410.f/480.f&&y<=478.f/480.f;}
''')
 s=once(s,'static void clear_edges_locked(void){','static void clear_edges_locked(void){pause_resume_clear_locked();')
 a='static bool native_pointer_enabled_locked(void){return touch_mode==USM_TOUCH_NATIVE_MENU&&!menu_open;}'
 b=a+'''
static bool pause_resume_recent_locked(uint64_t now){return pause_resume_actor&&pause_resume_seen&&now>=pause_resume_seen&&now-pause_resume_seen<UINT64_C(180000000);}
void usm_pad_pause_resume_seen(uint64_t actor,uint64_t now){if(!actor||!now)return;pthread_mutex_lock(&lock);if(native_pointer_enabled_locked()){
 if(actor!=pause_resume_actor||!pause_resume_recent_locked(now))pause_resume_cancel_locked();
 pause_resume_actor=actor;pause_resume_seen=now;
}pthread_mutex_unlock(&lock);}
void usm_pad_pause_resume_clear(void){pthread_mutex_lock(&lock);pause_resume_clear_locked();pthread_mutex_unlock(&lock);}
'''
 s=once(s,a,b)
 a='bool usm_pad_native_pointer_begin(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_begin(&native_pointer,owner,x,y,now);pthread_mutex_unlock(&lock);return r;}'
 b='''bool usm_pad_native_pointer_begin(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=false;uint64_t t=clock_ns();
 if(native_pointer_enabled_locked()&&!pause_resume_owner){
  if(owner&&!native_pointer.owner&&!native_pointer.delivered_owner&&!native_pointer.count&&pause_resume_recent_locked(t)&&pause_resume_hit(x,y)){
   pause_resume_owner=owner;pause_resume_touch_actor=pause_resume_actor;pause_resume_down=t;pause_resume_dragged=false;r=true;
  }else if(!pause_resume_recent_locked(t)||!pause_resume_hit(x,y))r=usm_native_pointer_begin(&native_pointer,owner,x,y,now);
 }
 pthread_mutex_unlock(&lock);return r;}'''
 s=once(s,a,b)
 a='bool usm_pad_native_pointer_move(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_move(&native_pointer,owner,x,y,now);pthread_mutex_unlock(&lock);return r;}'
 b='''bool usm_pad_native_pointer_move(uint64_t owner,float x,float y,uint32_t now){pthread_mutex_lock(&lock);bool r=false;
 if(owner&&pause_resume_owner==owner){if(!pause_resume_hit(x,y))pause_resume_dragged=true;r=true;}
 else r=native_pointer_enabled_locked()&&usm_native_pointer_move(&native_pointer,owner,x,y,now);pthread_mutex_unlock(&lock);return r;}'''
 s=once(s,a,b)
 a='bool usm_pad_native_pointer_finish(uint64_t owner,float x,float y,bool commit,uint32_t now){pthread_mutex_lock(&lock);bool r=native_pointer_enabled_locked()&&usm_native_pointer_finish(&native_pointer,owner,x,y,commit,now);pthread_mutex_unlock(&lock);return r;}'
 b='''bool usm_pad_native_pointer_finish(uint64_t owner,float x,float y,bool commit,uint32_t now){pthread_mutex_lock(&lock);bool r=false;
 if(owner&&pause_resume_owner==owner){uint64_t t=clock_ns();
  if(commit&&native_pointer_enabled_locked()&&!pause_resume_dragged&&pause_resume_hit(x,y)&&pause_resume_recent_locked(t)&&pause_resume_touch_actor==pause_resume_actor&&t>=pause_resume_down&&t-pause_resume_down<=UINT64_C(1200000000)&&!(held_locked()&BIT(USM_PAUSE))&&!edge_count[USM_PAUSE]){
   enqueue_locked(USM_PAUSE,owner,t,++edge_order);pause_resume_actor=pause_resume_seen=0;
  }
  pause_resume_cancel_locked();r=true;
 }else r=native_pointer_enabled_locked()&&usm_native_pointer_finish(&native_pointer,owner,x,y,commit,now);
 pthread_mutex_unlock(&lock);return r;}'''
 s=once(s,a,b)
 s=once(s,'if(drag.owner==owner)clear_camera_locked();','if(drag.owner==owner)clear_camera_locked();if(pause_resume_owner==owner)pause_resume_cancel_locked();')
 return s

if __name__=='__main__':
 import argparse
 from pathlib import Path
 p=argparse.ArgumentParser()
 p.add_argument('--hud',type=Path,required=True)
 p.add_argument('--pad',type=Path,required=True)
 p.add_argument('--header',type=Path,required=True)
 p.add_argument('--out',type=Path,required=True)
 a=p.parse_args();a.out.mkdir(parents=True,exist_ok=True)
 for src,fn in [(a.hud,transform_hud),(a.pad,transform_pad),(a.header,transform_header)]:
  (a.out/src.name).write_text(fn(src.read_text()))
