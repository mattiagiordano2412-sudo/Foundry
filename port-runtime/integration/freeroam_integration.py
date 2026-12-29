"""Reversible, isolated R8 Free Roam candidate. Apply only to private runtime copy.
No original asset changes or fabricated save/unlock. Dynamic getter override exact flag.
"""
def once(s,a,b):
 if s.count(a)!=1:raise ValueError(f'expected one anchor {a[:90]!r}, got {s.count(a)}')
 return s.replace(a,b,1)
def platform(s):
 s=once(s,'static const char* map_dev(const char* p, char* buf, size_t n) {','#include "freeroam_session.h"\n#include "session_paths.h"\nstatic const char* map_dev(const char* p, char* buf, size_t n) {')
 s=once(s,'    const char* dir = NULL;\n    size_t skip = 0;','    const char* dir = NULL;\n    const char*save_root=usm_free_save_root(g_save_dir);\n    if(!save_root)return NULL;\n    size_t skip = 0;')
 for old,new in [('dir = g_save_dir, skip = 6','dir = save_root, skip = 6'),('dir = g_save_dir, skip = 17','dir = save_root, skip = 17'),('dir = g_save_dir, skip = 16','dir = save_root, skip = 16')]:s=once(s,old,new)
 return s
def registry(s):
 anchor='/* the full path of key h plus sub ("" for none) */'
 insert='''/* Free Roam uses a fresh save root; registry state is restored on returning
   to the original title. Do not copy campaign profile/save files to sandbox. */
static RegVal r8_free_reg[256];static char r8_free_keys[64][200];
static int r8_free_nreg,r8_free_dirty,r8_free_saved;
bool usm_free_registry_enter(void){pthread_mutex_lock(&g_reg_m);
    if(r8_free_saved){pthread_mutex_unlock(&g_reg_m);return false;}
    if(g_nreg<0)reg_load();
    memcpy(r8_free_reg,g_reg,sizeof g_reg);memcpy(r8_free_keys,g_keys,sizeof g_keys);
    r8_free_nreg=g_nreg;r8_free_dirty=g_reg_dirty;r8_free_saved=1;g_reg_dirty=0;
    pthread_mutex_unlock(&g_reg_m);return true;}
void usm_free_registry_restore(void){pthread_mutex_lock(&g_reg_m);
    if(r8_free_saved){if(g_reg_dirty)reg_save(); /* still isolated path */
       memcpy(g_reg,r8_free_reg,sizeof g_reg);memcpy(g_keys,r8_free_keys,sizeof g_keys);
       g_nreg=r8_free_nreg;g_reg_dirty=r8_free_dirty;r8_free_saved=0;}
    pthread_mutex_unlock(&g_reg_m);}
'''
 return once(s,anchor,insert+anchor)
def hud(s):
 s=once(s,'static uint32_t usm_title_actor;static uint64_t usm_title_seen;','''#include "freeroam_session.h"
#include "session_paths.h"
#include <stdatomic.h>
static USMFreeMenu r8_free_menu;static _Atomic uint64_t r8_free_title_seen;static _Atomic bool r8_free_art_ready;
static uint32_t usm_title_actor;static uint64_t usm_title_seen;''')
 s=once(s,'    usm_title_actor=a;usm_title_seen=usm_now_ns();','    usm_title_actor=a;usm_title_seen=usm_now_ns();atomic_store(&r8_free_title_seen,usm_title_seen);') if '    usm_title_actor=a;usm_title_seen=usm_now_ns();' in s else once(s,' usm_title_actor=a;usm_title_seen=usm_now_ns();',' usm_title_actor=a;usm_title_seen=usm_now_ns();atomic_store(&r8_free_title_seen,usm_title_seen);')
 anchor='bool usm_title_map_cursor(int32_t*x,int32_t*y){'
 extra='''/* Real title only. Extra action uses original New Game row on completion;
   session path prepared and registry snapshotted before original dispatch. */
extern bool usm_free_registry_enter(void);extern void usm_free_registry_restore(void);
static const char* r8_free_prepare(void*unused){(void)unused;if(!usm_free_prepare_path(g_save_dir)||!usm_free_registry_enter())return NULL;return usm_free_prepared_path();}
static void r8_free_restore(void*unused){(void)unused;usm_free_registry_restore();vlog("[FREE] returned to original title; campaign root restored\\n");}
bool usm_free_title_visible(void){uint64_t t=usm_now_ns(),last=atomic_load(&r8_free_title_seen);return !usm_free_mode_active()&&last&&t>=last&&t-last<180000000ull;}
void usm_free_title_art_ready(bool ready){atomic_store(&r8_free_art_ready,ready);}
void usm_free_title_tick(void){usm_free_menu_observe(&r8_free_menu,usm_now_ns(),title_recent(),r8_free_restore,NULL);}
void usm_free_title_event(unsigned msg,int32_t x,int32_t y){
    const bool ready=atomic_load(&r8_free_art_ready)&&title_recent()&&title_pointer_ready(usm_title_actor);const uint64_t t=usm_now_ns();
    if(msg==0x0201u)usm_free_menu_down(&r8_free_menu,x,y,t,ready);
    else if(msg==0x0202u&&r8_free_menu.down){if(usm_free_menu_up(&r8_free_menu,x,y,t,ready,r8_free_prepare,NULL))vlog("[FREE] sandbox selected; dispatching original New Game\\n");}
}
''';s=once(s,anchor,extra+anchor)
 s=once(s,' int i=title_hit(*x,*y);if(i<0){*x=-32;*y=-32;return true;}',' int i=title_hit(*x,*y);if(usm_free_hit(*x,*y)&&(r8_free_menu.down||usm_free_mode_active()))i=1; /* original New Game */\n if(i<0){*x=-32;*y=-32;return true;}')
 return s

def user32(s):
 s=once(s,'    uint32_t out=ARG(0); USMNativeMsg m;','    uint32_t out=ARG(0); USMNativeMsg m;\n    extern void usm_free_title_tick(void);extern void usm_free_title_event(unsigned,int32_t,int32_t);usm_free_title_tick();')
 a='    extern bool usm_pc_options_map_cursor(int32_t*,int32_t*);\n    if(m.message!=USM_WM_KEYUP';b='    if(remove&&!key)usm_free_title_event(m.message,m.x,m.y);\n    extern bool usm_pc_options_map_cursor(int32_t*,int32_t*);\n    if(m.message!=USM_WM_KEYUP';s=once(s,a,b);return s

def gl(s):
 return once(s,'static float bb_scale, bb_ox, bb_oy;','''static float bb_scale, bb_ox, bb_oy;
bool usm_free_viewport(int*out){if(!out||!bb_w||!bb_h||bb_scale<=0)return false;
 out[0]=(int)lroundf(bb_ox);out[1]=(int)lroundf(bb_oy);
 out[2]=(int)lroundf(bb_w*bb_scale);out[3]=(int)lroundf(bb_h*bb_scale);
 return out[2]>0&&out[3]>0;}''')
def options(s):
 s=once(s,'void options_menu_render(uint32_t screen_w, uint32_t screen_h) {\n    if (!g_open && !options_show_fps()) return;','''extern bool usm_free_title_visible(void);extern void usm_free_title_art_ready(bool);extern bool usm_free_viewport(int*);
void options_menu_render(uint32_t screen_w,uint32_t screen_h){
    const bool show_free=!g_open&&usm_free_title_visible();
    if(!show_free)usm_free_title_art_ready(false);
    if(!g_open&&!options_show_fps()&&!show_free)return;''')
 s=once(s,'    if(!s_prog||!s_font_tex)return;','    if(!s_prog||!s_font_tex){usm_free_title_art_ready(false);return;}')
 s=once(s,'    /* FPS Counter overlay if enabled */','''    /* Extra, original-title-only action; use the owner's genuine glyph atlas.
       Logical 640x480 button transformed exactly into the game's letterbox. */
    if(show_free){int vp[4];if(s_original_font&&usm_free_viewport(vp)){
        glViewport(vp[0],vp[1],vp[2],vp[3]);
        draw_rect(64,597,508,99,.025f,.02f,.025f,.98f);
        draw_rect(69,602,498,89,.38f,.06f,.045f,.96f);flush_verts(0);
        draw_text_box(78,608,480,77,3.8f,"FREE ROAM",1,1,.76f,.40f,1);flush_verts(1);
        usm_free_title_art_ready(true);cleanup_gui_gl_state();return;
    }usm_free_title_art_ready(false);}
    /* FPS Counter overlay if enabled */''')
 return s
