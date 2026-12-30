"""Scoped native original-menu target resolution & text layout correction.
Applied after latest R8 mobile adaptation. Does not alter gameplay quality.
"""
def once(s,a,b):
 assert s.count(a)==1,(a,s.count(a))
 return s.replace(a,b)
def gl(s):
 # Direct menu and loading markers are atomic observations from original UI.
 s=once(s,'static void apply_render_scale(void) {','''#include "native_ui_resolution.h"
#if defined(USM_IOS) || defined(USM_NATIVE_UI_QA)
extern bool usm_ios_gl_drawable_size(int*,int*);
#endif
extern bool usm_direct_menu_active(void),usm_loading_active(void),usm_press_start_active(void);
/* Native original or supplemental touch settings: preserve pixel-resolution text.
   This is independent of 3D world rendering preferences and only changes targets
   between frames. Do not classify a gameplay hint or cinematic as a menu. */
static bool ui_resolution_scene(void){
 return usm_pad_menu_is_open()||options_menu_is_open()||usm_direct_menu_active()
        ||usm_loading_active()||usm_press_start_active();
}
static unsigned native_ui_hold;static bool native_menu_size_failed;
static void apply_render_scale(void) {''')
 s=once(s,'''    int w = (s_base_w * pct / 100) & ~1, h = (s_base_h * pct / 100) & ~1;
    if (w < 160) w = 160;
    if (h < 90) h = 90;''','''    int dw=0,dh=0;
#if defined(USM_IOS) || defined(USM_NATIVE_UI_QA)
    usm_ios_gl_drawable_size(&dw,&dh);
#endif
    bool native_ui=!native_menu_size_failed&&ui_resolution_scene();
    if(native_ui)native_ui_hold=3;else if(native_ui_hold){native_ui_hold--;native_ui=true;}
    USMUiSize q=usm_ui_render_size(s_base_w,s_base_h,pct,dw,dh,native_ui);
    int w=q.w,h=q.h;''')
 s=once(s,'    g_screen_w = w, g_screen_h = h;\n    extern void usm_android_set_buffer_size', '    int old_w=g_screen_w,old_h=g_screen_h;\n    g_screen_w = w, g_screen_h = h;\n    extern void usm_android_set_buffer_size')
 s=once(s,'    egl_make_surface();\n    if (g_main_vao) glBindVertexArray(g_main_vao);\n    /* the backbuffer', """    if(!egl_make_surface()){
        if(native_ui){native_menu_size_failed=true;native_ui_hold=0;}
        vlog("gl: resize refused; restoring previous buffer %dx%d\\n",old_w,old_h);
        if(s_surface!=EGL_NO_SURFACE){eglMakeCurrent(s_display,EGL_NO_SURFACE,EGL_NO_SURFACE,s_context);eglDestroySurface(s_display,s_surface);s_surface=EGL_NO_SURFACE;}
        g_screen_w=old_w;g_screen_h=old_h;
        usm_android_set_buffer_size(old_w,old_h);
        if(!egl_make_surface())return;
    }
    if (g_main_vao) glBindVertexArray(g_main_vao);
    /* the backbuffer""")
 s=once(s,'vlog("gl: render scale %d%%: window buffer %dx%d -> %dx%d\\n", pct, g_screen_w, g_screen_h, w, h);','vlog("gl: %s resolution %d%%: window buffer %dx%d -> %dx%d\\n",native_ui?"native menu":"world",pct,g_screen_w,g_screen_h,w,h);')
 s=once(s,'int grade = ios_grade_enabled();\n    int need_post_or_fg', '''int grade = ios_grade_enabled();
    /* FXAA blends glyph edges, and temporal blending of the prior animated
       frontend can create ghosted letters. Never apply world post-effects
       to original menu text. The fixed high-resolution UI needs neither. */
    if(ui_resolution_scene()){fg=fxaa=sharp=grade=interp60=0;interp_world=false;prior_interp_world=false;s_frame_textures_ready=0;}
    int need_post_or_fg''')
 return s
def options(s):
 # Status/hint mutually exclusive for exact expiry frame.
 s=once(s,'    /* Status message */\n    if (s_status_timer > 0 && s_status_msg) {','    /* Status message OR footer hint; never draw both on the same frame. */\n    bool showing_status=s_status_timer>0&&s_status_msg;\n    if(showing_status){')
 s=once(s,'if(s_status_timer<=0){char hint[96];','if(!showing_status){char hint[96];')
 return s

def hud(s):
 s=once(s,'static bool pcopt_live(void){return title_mem(0x965de0u,4)&&pcopt_active(LD32(0x965de0u));}', '''static bool pcopt_live(void){return title_mem(0x965de0u,4)&&pcopt_active(LD32(0x965de0u));}
static _Atomic uint64_t pcopt_menu_seen;
bool usm_pc_options_visual_active(void){
 uint64_t t=atomic_load(&pcopt_menu_seen),now=usm_now_ns();return t&&now>=t&&now-t<350000000ull;
}
bool usm_pc_options_manager_active(void){return pcopt_live();}
void usm_pc_options_clear_visual(void){atomic_store(&pcopt_menu_seen,0);}
/* Native original manager vtable slot zero is 5b7170, which accepts
   WM_KEYUP/ESC and hands control back to the original options loop at 5a9937.
   Invoke that actual event method on the guest game thread (not wndproc).
   Original modal/exit handling remains authoritative. */
bool usm_pc_options_native_back(Ctx*c){
 if(!c||!pcopt_live())return false;
 uint32_t m=LD32(0x965de0u),vt=LD32(m);
 if(!title_mem(vt,4)||LD32(vt)!=0x5b7170u)return false;
 uint32_t old_ecx=c->ecx,old_esp=c->esp;
 uint32_t args[3]={0x101u,0x1bu,0xc0000001u};
 c->ecx=m;guest_call(0x5b7170u,3,args);c->ecx=old_ecx;c->esp=old_esp;
 usm_pc_options_clear_visual();
 vlog("[MOBILE MENU] native Back handler dispatched: active=%d mode=%u result=%x modal=%u\\n",pcopt_live(),LD32(0x9659a8u),LD32(0x922988u),(unsigned)LD8(0x965dfdu));
 return true;
}

/* Completed taps in the exact original manager only. The original guest
   receives all ordinary audio/video interactions; no PC binding tab click. */
int usm_pc_options_touch_route(unsigned kind,int32_t x,int32_t y){
 static uint32_t manager;static int armed;
 if(!pcopt_live()){manager=0;armed=0;usm_pc_options_clear_visual();return 0;}
 uint32_t m=LD32(0x965de0u);
 if(manager!=m){manager=m;armed=0;}
 int hit=(x>=454&&x<606&&y>=46&&y<112)?2:
         (x>=42&&x<314&&y>=412&&y<480)?3:0;
 if(kind==0x201u){armed=hit?hit:-1;return hit?1:0;}
 if(kind==0x200u)return armed>0||(!armed&&hit)?1:0;
 if(kind!=0x202u)return 0;
 int a=armed;armed=0;
 if(a<=0)return 0;
 return a==hit?a:1;
}
''')
 s=once(s,'usm_pad_tutorial_forget();usm_touch_mark_direct_menu();\n uint32_t sp=c->esp,ra=LD32(sp),id=', 'usm_pad_tutorial_forget();usm_touch_mark_direct_menu();atomic_store(&pcopt_menu_seen,usm_now_ns());\n uint32_t sp=c->esp,ra=LD32(sp),id=')
 return s

def user32(s):
 a='    if(remove&&!key)usm_free_title_event(m.message,m.x,m.y);'
 b='''    extern int usm_pc_options_touch_route(unsigned,int32_t,int32_t);
    extern void options_menu_open_touch_controls(void);
    extern bool usm_pc_options_native_back(Ctx*);
    if(remove&&!key){
        int route=usm_pc_options_touch_route(m.message,m.x,m.y);
        if(route==2){options_menu_open_touch_controls();c->eax=0;return;}
        if(route==1){c->eax=0;return;}
        if(route==3){usm_pc_options_native_back(c);c->eax=0;return;}
    }
    if(remove&&!key)usm_free_title_event(m.message,m.x,m.y);'''
 s=once(s,a,b)
 return s

def controls(s):
 s=once(s,'void options_menu_toggle(void) {','''static _Atomic bool native_controls_request;
void options_menu_open_touch_controls(void){
    atomic_store(&native_controls_request,true);
}
void options_menu_service_native_request(void){
    extern bool usm_pc_options_visual_active(void);
    if(!atomic_exchange(&native_controls_request,false)||g_open||!usm_pc_options_visual_active())return;
    g_tab=TAB_CONTROLS;g_row=0;menu_confirm=-1;g_open=1;
    usm_pad_menu_set_open(true);refresh_ram_row();
    vlog("[MOBILE MENU] native controls opened\\n");
}
void options_menu_toggle(void) {''')
 # Overlay a genuine original font Back label in blank original footer, not a new layout.
 a='void options_menu_render(uint32_t screen_w,uint32_t screen_h){'
 s=once(s,a,'extern bool usm_pc_options_visual_active(void);\n'+a+'\n    const bool show_pc_back=!g_open&&usm_pc_options_visual_active();')
 for a,b in (
  ('&&!show_free)return;','&&!show_free&&!show_pc_back)return;'),
  ('&&!show_free&&!labels)return;','&&!show_free&&!labels&&!show_pc_back)return;')):
  if a in s:s=once(s,a,b);break
 else:raise AssertionError('render gating')
 anchor='    /* Extra, original-title-only action;'
 s=once(s,anchor,'''    if(show_pc_back&&s_original_font){
        /* The guest already draws the red footer. The left 42..314 / 418..470
           cell is intentionally blank in original Audio and Video. */
        glViewport(0,0,g_screen_w,g_screen_h);
        draw_text_box(100,635,500,60,2.95f,"BACK",1,1,.95f,.84f,1);
        flush_verts(1);cleanup_gui_gl_state();return;
    }

'''+anchor)
 s=once(s,'    /* Solid shapes pass (mode = 0) */\n    /* Dark semi-transparent backdrop */',"""    /* Opaque full-screen mobile options backdrop prevents guest labels
       bleeding through the touch-only page. Text canvas remains aspect-correct. */
    glViewport(0,0,g_screen_w,g_screen_h);
    draw_rect(0,0,screen_w,screen_h,.035f,.022f,.027f,1.f);
    flush_verts(0);
    glViewport((g_screen_w-vw)/2,(g_screen_h-vh)/2,vw,vh);
    /* Solid shapes pass (mode = 0) */
    /* Dark semi-transparent backdrop */""")
 return s

def pause_footer(s):
 a='static bool pause_text_reflow(Ctx*c,uint32_t sp){'
 b='''/* Original pause common navigation FEText children. Only the exact
   footer, never general frontend or gameplay strings, is fitted. */
static bool pause_footer_text(Ctx*c,uint32_t sp){
 uint32_t common=pause_resume_common(),p=c->esi;
 if(!common||!pause_resume_live||!title_mem(common,0x28)||!title_mem(p,0x68)||LD32(p)!=0x879fe0u
    ||!title_mem(sp,72)||LD32(sp)!=0x61774au)return false;
 uint32_t caller=LD32(sp+68);
 if(!((caller==0x61c509u&&p==LD32(common+0x20))||(caller==0x61c517u&&p==LD32(common+0x24))))return false;
 float rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32),w=frontend_run_width(sp);
 if(!isfinite(rawx)||!isfinite(rawy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy)||rawy<405.f||rawy>475.f||w<20.f||w>600.f)return false;
 /* Preserve original text and alignment. The original common may have two
    labels, so require a long prompt occupying the center, not side labels. */
 if(rawx<220.f||rawx>420.f||w<80.f)return false;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 float f=fminf(2.4f,480.f/(w*hx));if(!isfinite(f)||f<1.01f)return false;
 STF32(sp+12,title_unx(320.f-w*f*hx*.5f));
 STF32(sp+16,title_uny(444.f+(y-rawy)*f*hy));
 STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool noted;if(!noted){noted=true;vlog("[MOBILE MENU] actual pause footer enlarged\\n");}
 return true;
}
'''+a
 s=once(s,a,b)
 s=once(s,'||pause_text_reflow(c,sp)||','||pause_footer_text(c,sp)||pause_text_reflow(c,sp)||')
 return s

def input_poll(s):
 return once(s,"    s_last_poll_us = now_us;\n\n    padUpdate(&pad);","    s_last_poll_us = now_us;\n    extern void options_menu_service_native_request(void);\n    options_menu_service_native_request();\n\n    padUpdate(&pad);")
