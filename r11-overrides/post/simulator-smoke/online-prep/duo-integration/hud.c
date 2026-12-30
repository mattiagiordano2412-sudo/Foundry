/* HUD distortion fix: a port of FusionFix's Frontend.ixx (UltimateSpiderMan.FusionFix).

   The game lays its 2D out on a 640x480 canvas that its UI matrix (0x76a760) stretches over the whole back buffer, so on a
   wide screen every HUD element, comic panel and menu is stretched sideways. FusionFix keeps the canvas at 4:3 proportions
   and fixes everything that goes around the matrix:

     fHudScaleX = min(1, 1 / diff)      fHudScaleY = min(1, diff)           diff = (width / height) / (4/3)
     fHudOffset = 240 * (constraint - 4/3)      constraint = the HUD width as an aspect ratio, 4:3 .. the screen's

   - the UI matrix is scaled (BuildUIMatrix 76a760, SetHUDWorldToView 76b8c0, comic panels 743440);
   - things that bypass the matrix are converted: projected points (ProjectHUDPoint 76c6b0, ProjectHUDMatrixPoint 501b20),
     the radar viewport (76b6d0), full-screen quads, fades and videos (ListAddQuad 77afe0), menu widget rectangles, hit boxes
     and text (582e40, 584fa0, 5b24f0);
   - widgets that sit at the left or right edge of the screen keep to the edge of the HUD width (fWidgetOffset: health,
     radar, race, timer, pursuit, challenge gauge, edge panels), through ListAddQuad / ListAddString / ListAddMesh.

   FusionFix hooks call sites (MakeCALL) and function entries; here every hook is a function in native.txt and the call
   sites are told apart by their return address, which is the first thing on the guest stack. The mid-function hooks (the
   menu pillarbox masks, the panel mesh offset) are the same: they sit right before a call, so the callee gets the check.
   Every address was matched against the byte patterns of FusionFix's source in the USM.exe of this project.

   Not ported: the device->Clear behind a full-screen menu texture (this renderer clears the frame to black anyway), and the
   gameplay FOV factor of the camera flash (the Hor+ code in widescreen.c uses 1, too).

   <save>/hud_ar.txt (the launcher's "HUD width") is the HUD width as an aspect ratio, 0 / missing = the HUD is left alone.
   <save>/hud_fix.txt holding 0 turns this port off and brings back gl.c's older per-draw squeeze for that width. */
#include <math.h>
#include <stdio.h>
#include <string.h>
#include "usm_android.h"
#include "r11_hud_geometry.h"

extern float g_aspect_diff;  /* d3d9_null.c: (back buffer w / h) / (4/3), 1 until the device exists */
void usm_movie_size(uint32_t* w, uint32_t* h);  /* bink.c */

#define NGL_CUR_SCENE  0x971f00u
#define WHITE_TEXTURE  0x973840u   /* the game's global holding its 1x1 white texture */
#define SLIDER_VTABLE  0x88e6f8u
#define COMIC_TEX_VT   0x8a9e58u
#define COMIC_CAMERA   0x7419c0u   /* the comic-camera component's Render (vtable slot 5) */
#define SENTINEL       0xfffffff0u

void fo_770360(Ctx* c); void fo_77afe0(Ctx* c); void fo_779c40(Ctx* c); void fo_76a760(Ctx* c); void fo_76b8c0(Ctx* c);
void fo_76b6d0(Ctx* c); void fo_76c6b0(Ctx* c); void fo_501b20(Ctx* c); void fo_61a3a0(Ctx* c); void fo_641990(Ctx* c);
void fo_60cf40(Ctx* c); void fo_615b90(Ctx* c); void fo_628350(Ctx* c); void fo_60e260(Ctx* c); void fo_616a60(Ctx* c);
void fo_743440(Ctx* c); void fo_582e40(Ctx* c); void fo_5b24f0(Ctx* c); void fo_594df0(Ctx* c); void fo_584fa0(Ctx* c);
void rc_call(Ctx* c, uint32_t target, uint32_t ret);

/* ---- configuration and the screen's numbers ---- */
static float g_ar_cfg;  /* the HUD width: 0 = off */
static int g_enabled = -1;

static void load_cfg(void) {
    if (g_enabled >= 0) return;
    float v = 0;
    int fix = 1;
    FILE* f = fopen(USM_DIR "hud_ar.txt", "r");
    if (f) {
        if (fscanf(f, "%f", &v) != 1 || v < 1.f || v > 4.f) v = 0;
        fclose(f);
    }
    f = fopen(USM_DIR "hud_fix.txt", "r");
    if (f) {
        int x;
        if (fscanf(f, "%d", &x) == 1 && x == 0) fix = 0;
        fclose(f);
    }
    g_ar_cfg = v;
    g_enabled = v > 0 && fix;
    vlog("hud fix (FusionFix port) %s: HUD width %.3f (hud_ar.txt), hud_fix.txt %s\n", g_enabled ? "on" : "off", v, fix ? "on" : "0");
}

typedef struct { float sx, sy, off, d; } Hud;

/* 1 and fills *h when the fix is on and the screen is not 4:3 */
static int hud_get(Hud* h) {
    load_cfg();
    if (!g_enabled) return 0;
    float d = g_aspect_diff;
    if (!(fabsf(d - 1.0f) > 0.0005f) || !isfinite(d) || d <= 0) return 0;
    h->d = d;
    h->sx = fminf(1.0f, 1.0f / d);
    h->sy = fminf(1.0f, d);
    float aspect = d * (4.0f / 3.0f), con = g_ar_cfg > 0 ? g_ar_cfg : aspect;
    con = fmaxf(4.0f / 3.0f, fminf(con, aspect));
    h->off = 240.0f * (con - 4.0f / 3.0f);
    return 1;
}
/* gl.c: with this port on, its per-draw squeeze stays out of the way */
int hud_port_active(void) {
    Hud h;
    return hud_get(&h);
}

static inline float HudX(const Hud* h, float x) { return 320.0f + (x - 320.0f) * h->sx; }
static inline float HudY(const Hud* h, float y) { return 240.0f + (y - 240.0f) * h->sy; }
static inline float UnX(const Hud* h, float x) { return 320.0f + (x - 320.0f) / h->sx; }
static inline float UnY(const Hud* h, float y) { return 240.0f + (y - 240.0f) / h->sy; }

static int on_backbuffer(void) {  /* FusionFix's IsBackBufferScene: the current scene's target has flag 4 */
    uint32_t scene = LD32(NGL_CUR_SCENE);
    if (!scene) return 0;
    uint32_t target = LD32(scene + 0x334);
    return target && (LD32(target + 0x34) & 4);
}

#define HUD_BB(h) (hud_get(&(h)) && on_backbuffer())

static float g_woff;  /* fWidgetOffset: the shift of the widget being drawn, in canvas units */
#ifdef USM_UPDATE_ENABLED
#include "layout_profile.h"
#endif
static float usm_layout_radar_center(void){
#ifdef USM_UPDATE_ENABLED
 const USMLayoutProfile*p=usm_patch_layout();if(p&&usm_layout_profile_valid(p))return p->radar_center;
#endif
 return 92.f;
}
static float g_radar_yoff; /* only within verified original DrawRadar scope */
#include <stdatomic.h>


/* finish a function that was replaced outright: pop the return address and `nargs` arguments (ret N) */
static void ret_pop(Ctx* c, uint32_t eax, int nargs) {
    uint32_t ra = LD32(c->esp);
    c->eax = eax;
    c->esp += 4 + 4 * (uint32_t)nargs;
    c->target = ra;
}

/* ---- the UI matrix ---- */
static void scale_ui_matrix(const Hud* h, uint32_t m) {
    for (uint32_t i = 0; i < 16; i += 4) {
        STF32(m + 4 * i, LDF32(m + 4 * i) * h->sx);
        STF32(m + 4 * (i + 1), LDF32(m + 4 * (i + 1)) * h->sy);
    }
}

void f_76a760(Ctx* c) {  /* BuildUIMatrix(float* matrix), cdecl; FusionFix hooks the call at 76b438 only */
    uint32_t m = ARG(1);
    int ours = LD32(c->esp) == 0x76b43du;
    fo_76a760(c);
    Hud h;
    if (ours && m && HUD_BB(h)) scale_ui_matrix(&h, m);
}

void f_76b8c0(Ctx* c) {  /* SetHUDWorldToView(const float* matrix), cdecl; the call at 640edb */
    uint32_t m = ARG(1), ra = LD32(c->esp);
    Hud h;
    if (ra != 0x640ee0u || !m || !HUD_BB(h)) { fo_76b8c0(c); return; }
    float save[16];
    for (int i = 0; i < 16; i++) save[i] = LDF32(m + 4 * i);
    scale_ui_matrix(&h, m);
    fo_76b8c0(c);
    for (int i = 0; i < 16; i++) STF32(m + 4 * i, save[i]);
}

/* ---- projected points: NGL returns screen coordinates after the viewport; back to canvas units before the game places its quad ---- */
void f_76c6b0(Ctx* c) {  /* ProjectPoint(Vector4* result, Vector4 point), cdecl; five call sites */
    uint32_t sp = c->esp, ra = LD32(sp), res = LD32(sp + 4);
    fo_76c6b0(c);
    if (ra != 0x57c409u && ra != 0x628925u && ra != 0x6295bbu && ra != 0x62a1e4u && ra != 0x62a53cu) return;
    Hud h;
    if (!res || !HUD_BB(h)) return;
    STF32(res, UnX(&h, LDF32(res)) - g_woff);
    STF32(res + 4, UnY(&h, LDF32(res + 4)));
}

void f_501b20(Ctx* c) {  /* ProjectHUDMatrixPoint(float* result, const float* matrix, const float* point), cdecl; seven call sites */
    uint32_t sp = c->esp, ra = LD32(sp), res = LD32(sp + 4);
    fo_501b20(c);
    switch (ra) {
    case 0x63253bu: case 0x6326b7u: case 0x60e54au: case 0x6124cdu: case 0x612b0bu: case 0x619e36u: case 0x61a056u: break;
    default: return;
    }
    Hud h;
    if (!res || !HUD_BB(h)) return;
    STF32(res, UnX(&h, LDF32(res)));
    STF32(res + 4, UnY(&h, LDF32(res + 4)));
}

void f_76b6d0(Ctx* c) {  /* SetViewport(left, top, right, bottom), cdecl; the radar's, call at 641aa1 */
    uint32_t sp = c->esp;
    Hud h;
    if (LD32(sp) == 0x641aa6u && HUD_BB(h)) {
        float l = LDF32(sp + 4), t = LDF32(sp + 8), r = LDF32(sp + 12), b = LDF32(sp + 16);
#ifdef USM_HOST
        static unsigned trace;if(trace++<8)vlog("[R9VIEW] raw=(%.1f,%.1f %.1f,%.1f) shifted=(%.1f,%.1f %.1f,%.1f)\n",(double)l,(double)t,(double)r,(double)b,(double)HudX(&h,l+g_woff),(double)HudY(&h,t+g_radar_yoff),(double)HudX(&h,r+1.f+g_woff)-1,(double)HudY(&h,b+1.f+g_radar_yoff)-1);
#endif
        STF32(sp + 4, HudX(&h, l + g_woff));
        STF32(sp + 8, HudY(&h, t + g_radar_yoff));
        STF32(sp + 12, HudX(&h, r + 1.0f + g_woff) - 1.0f);  /* nglSetViewport takes inclusive right and bottom */
        STF32(sp + 16, HudY(&h, b + 1.0f + g_radar_yoff) - 1.0f);
    }
    fo_76b6d0(c);
}

/* ---- the render list: quads, strings, meshes ---- */
static uint32_t scratch_quad(void) {
    static uint32_t q;
    if (!q) q = GA(guest_alloc(0x100));
    return q;
}

/* the original ListAddQuad on a quad of our own (FusionFix's shListAddQuad.ccall: not through its own hook) */
static void add_quad_orig(Ctx* c, uint32_t quad) {
    c->esp -= 4;
    ST32(c->esp, quad);
    c->esp -= 4;
    ST32(c->esp, SENTINEL);
    fo_77afe0(c);
    c->esp += 4;
}

static void add_pillarbox(Ctx* c, float left, float top, float right, float bottom, float z) {
    uint32_t q = scratch_quad();
    for (uint32_t i = 0; i < 0x64; i += 4) ST32(q + i, 0);
    const float v[4][4] = {{left, top, 0, 0}, {right, top, 1, 0}, {left, bottom, 0, 1}, {right, bottom, 1, 1}};
    for (int i = 0; i < 4; i++) {
        STF32(q + 20 * i, v[i][0]);
        STF32(q + 20 * i + 4, v[i][1]);
        STF32(q + 20 * i + 8, v[i][2]);
        STF32(q + 20 * i + 12, v[i][3]);
        ST32(q + 20 * i + 16, 0xFF000000u);
    }
    STF32(q + 0x50, z);
    ST32(q + 0x54, 194);
    ST32(q + 0x58, 2);
    add_quad_orig(c, q);
}

static void side_bars(Ctx* c, const Hud* h, float z) {
    if (h->sx < 1.0f) {
        add_pillarbox(c, UnX(h, 0.0f), 0.0f, 0.0f, 480.0f, z);
        add_pillarbox(c, 640.0f, 0.0f, UnX(h, 640.0f), 480.0f, z);
    }
    if (h->sy < 1.0f) {
        add_pillarbox(c, 0.0f, UnY(h, 0.0f), 640.0f, 0.0f, z);
        add_pillarbox(c, 0.0f, 480.0f, 640.0f, UnY(h, 480.0f), z);
    }
}

#include "pad.h"
#include <stdatomic.h>
static _Atomic uint64_t usm_touch_menu_seen;
static _Atomic uint64_t usm_direct_menu_seen;
static _Atomic uint64_t usm_pause_resume_seen;
bool usm_pause_resume_available(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&usm_pause_resume_seen);
 return t&&n>=t&&n-t<180000000ull;
}
bool usm_direct_menu_active(void){
 uint64_t now=usm_now_ns(),t=atomic_load(&usm_direct_menu_seen);
 return t&&now>=t&&now-t<350000000ull;
}

static void usm_touch_mark_native_menu(void){
    uint64_t now=usm_now_ns(),prev=atomic_exchange(&usm_touch_menu_seen,now);
    /* Frontend has its own loop, not always f_73ea70. Publish actual observed context.
       No per-widget lock in steady state; the movie state still wins in pad.c. */
    if(!usm_pad_menu_recent(now,prev)||usm_pad_context_mode()==USM_TOUCH_WORLD)
        usm_pad_context_scene(true,false);
}
static void r8_loading_direct_clear(void);
static void usm_touch_mark_direct_menu(void){
 atomic_store(&usm_pause_resume_seen,0);usm_pad_pause_resume_clear();r8_loading_direct_clear();
 usm_touch_mark_native_menu();atomic_store(&usm_direct_menu_seen,usm_now_ns());
}
bool usm_touch_take_menu(void){return usm_pad_menu_recent(usm_now_ns(),atomic_load(&usm_touch_menu_seen));}
static void menu_trace_frontend(Ctx*c);
static void menu_trace_quad(Ctx*c);
static void menu_trace_ngl_text(Ctx*c);
static void menu_trace_mesh(Ctx*c);

#include <stdbool.h>
#include "android_heap.h"
#include "freeroam_session_mode.h"
#include "session_paths.h"
#include <stdatomic.h>
static USMFreeMenu r8_free_menu;static _Atomic uint64_t r8_free_title_seen;static _Atomic bool r8_free_art_ready,r8_free_mode_ready;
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
#include "menu_policy.h"
#include <pthread.h>
extern int duo_page(void);
extern int duo_title_native(int,int);
extern bool duo_title_free(int,int);
extern void duo_title_hide(void);
static float title_row_y(unsigned i){return title_slot_center(title_original_slot(i));}
/* Screen logical coordinates, after undoing HUD fit; user sees these same six cells. */
static int title_hit(int32_t x,int32_t y){
 return duo_title_native(x,y);
}
static float title_unx(float x){Hud h;return hud_get(&h)?UnX(&h,x):x;}
static float title_uny(float y){Hud h;return hud_get(&h)?UnY(&h,y):y;}
static void title_remember(uint32_t a){
 usm_title_actor=a;usm_title_seen=usm_now_ns();atomic_store(&r8_free_title_seen,usm_title_seen);usm_pad_tutorial_forget();usm_touch_mark_direct_menu();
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
/* Real title only. Extra action uses original New Game row on completion;
   session path prepared and registry snapshotted before original dispatch. */
extern bool usm_free_registry_enter(void);extern void usm_free_registry_restore(void);
extern bool usm_mode_can_enter(void),usm_mode_enter(void),usm_mode_restore(void);
extern void usm_free_profile_arm(void);
extern bool usm_free_file_transition_begin(void),usm_free_file_transition_ready(void);extern void usm_free_file_transition_end(void);
static const char* r8_free_prepare(void*unused){(void)unused;if(!usm_mode_can_enter()||!usm_free_prepare_path(g_save_dir)||!usm_free_registry_enter())return NULL;return usm_free_prepared_path();}
static bool r8_free_restore(void*unused){(void)unused;if(!usm_mode_restore())return false;extern void duo_leave(void);duo_leave();usm_free_registry_restore();vlog("[FREE] returned to original title; campaign root restored\n");return true;}
bool usm_free_title_visible(void){uint64_t t=usm_now_ns(),last=atomic_load(&r8_free_title_seen);return !usm_free_mode_active()&&atomic_load(&r8_free_mode_ready)&&last&&t>=last&&t-last<180000000ull;}
static _Atomic bool title_custom_gradient;
void usm_title_gradient_custom(bool ready){atomic_store(&title_custom_gradient,ready);}
void usm_free_title_art_ready(bool ready){atomic_store(&r8_free_art_ready,ready);if(!ready)atomic_store(&title_custom_gradient,false);}
bool usm_title_visual_visible(void){uint64_t t=usm_now_ns(),last=atomic_load(&r8_free_title_seen);return last&&t>=last&&t-last<180000000ull;}
#ifdef USM_UPDATE_ENABLED
static _Atomic uint64_t update_title_seen;
bool usm_update_title_visible(void){uint64_t t=usm_now_ns(),last=atomic_load(&update_title_seen);return last&&t>=last&&t-last<180000000ull;}
#endif
void usm_free_title_tick(void){bool title=title_recent();if(!title)duo_title_hide();
#ifdef USM_UPDATE_ENABLED
 atomic_store(&update_title_seen,title?usm_now_ns():0);
#endif
atomic_store(&r8_free_mode_ready,title&&!usm_free_mode_active()&&usm_free_file_transition_ready()&&usm_mode_can_enter());if(!usm_free_mode_active())return;if(!title){usm_free_menu_observe(&r8_free_menu,usm_now_ns(),false,r8_free_restore,NULL);return;}if(usm_free_file_transition_begin()){usm_free_menu_observe(&r8_free_menu,usm_now_ns(),true,r8_free_restore,NULL);usm_free_file_transition_end();}}
void usm_free_title_event(unsigned msg,int32_t x,int32_t y){
    const bool ready=atomic_load(&r8_free_art_ready)&&atomic_load(&r8_free_mode_ready)&&title_recent()&&title_pointer_ready(usm_title_actor)&&usm_mode_can_enter();const uint64_t t=usm_now_ns();
    extern bool duo_choice(unsigned,int,int,bool,uint64_t);
    if(title_recent()&&title_pointer_ready(usm_title_actor)&&atomic_load(&r8_free_art_ready)&&duo_choice(msg,x,y,ready,t)){usm_free_menu_cancel(&r8_free_menu);return;}
    if(duo_title_free(x,y)){x=150;y=430;} /* original free-session helper canonical internal coordinates */
    if(msg==0x0201u)usm_free_menu_down(&r8_free_menu,x,y,t,ready);
    else if(msg==0x0202u&&r8_free_menu.down){if(!usm_free_file_transition_begin()){usm_free_menu_cancel(&r8_free_menu);atomic_store(&r8_free_mode_ready,false);vlog("[FREE] existing save handles; selection canceled\n");return;}
        if(usm_free_menu_up(&r8_free_menu,x,y,t,ready,r8_free_prepare,NULL)){if(usm_mode_enter()){usm_free_profile_arm();vlog("[FREE] sandbox selected; dispatching original New Game\n");}else{usm_free_registry_restore();usm_free_menu_reset(&r8_free_menu);}}usm_free_file_transition_end();}
}
/* Confirmed native Duo configuration requests are consumed only on the guest
 * game thread. Original title vtable previous/next/confirm slots move to New
 * Game, then execute its true action; no synthetic touch or hardcoded screen tap. */
extern unsigned duo_title_confirm_pending(void);
extern void duo_title_confirm_cancel(void),duo_leave(void);
extern bool duo_title_confirm_commit(unsigned);
bool usm_duo_confirm_tick(Ctx*c){
 unsigned r=duo_title_confirm_pending();if(!r)return false;
 uint32_t a=usm_title_actor;
 if(!c||!title_recent()||duo_page()!=TITLE_DUO_PAGE){duo_title_confirm_cancel();return false;}
 if(!title_pointer_ready(a)||!atomic_load(&r8_free_art_ready)||!atomic_load(&r8_free_mode_ready)||!usm_mode_can_enter())return true;
 uint32_t vt=LD32(a),anim=LD32(a+0xe8);
 if(!title_mem(vt,0x50)||LD32(vt+0x3c)!=0x623500u||LD32(vt+0x40)!=0x6235e0u||LD32(vt+0x4c)!=0x6236c0u||!title_mem(anim,0x2e)){duo_title_confirm_cancel();return false;}
 if(LD8(anim+0x2d))return true;
 uint16_t row=LD16(a+0x104);uint32_t arg=0,old_ecx=c->ecx,old_esp=c->esp;
 if(row!=1){uint32_t f=((row+6-1)%6)<=3?0x623500u:0x6235e0u;
  c->ecx=a;guest_call(f,1,&arg);c->ecx=old_ecx;c->esp=old_esp;return true;}
 if(!usm_free_file_transition_begin()){duo_title_confirm_cancel();return false;}
 bool ok=duo_title_confirm_commit(r);uint64_t t=usm_now_ns();
 /* Legacy free-session helper uses a fixed internal hit token (not a cursor or
  * guest input message). Preserve original save/registry transaction exactly. */
 if(ok)ok=usm_free_menu_down(&r8_free_menu,150,430,t,true)&&usm_free_menu_up(&r8_free_menu,150,430,t,true,r8_free_prepare,NULL);
 if(ok)ok=usm_mode_enter();
 if(!ok){usm_free_registry_restore();usm_free_menu_reset(&r8_free_menu);duo_leave();usm_free_file_transition_end();return false;}
 usm_free_profile_arm();usm_free_file_transition_end();
 c->ecx=a;guest_call(0x6236c0u,1,&arg);c->ecx=old_ecx;c->esp=old_esp;
 vlog("[ROOM] exact original New Game confirm role=%u (no cursor)\n",r);return true;
}
bool usm_title_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!title_recent())return false;
 if(!title_pointer_ready(usm_title_actor)){*x=-32;*y=-32;return true;}
 int i=title_hit(*x,*y);if(duo_title_free(*x,*y)&&(r8_free_menu.down||usm_free_mode_active()))i=1; /* original New Game */
 if(i<0){*x=-32;*y=-32;return true;}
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

typedef struct {float s,x,y;} HealthFit;
static HealthFit health_fit={1,0,0};
static bool hp_name_prefix(uint32_t p,const char*n){if(!title_mem(p,0x48))return false;uint32_t a=LD32(p+0x44);size_t l=strlen(n);return title_mem(a,l)&&!memcmp(H(a),n,l);}
static HealthFit health_layout(const Hud*h,uint32_t panel,uint32_t caller,float off){
 HealthFit none={1,0,0};
 if(caller!=0x6359e4u&&caller!=0x6359f0u&&caller!=0x6359fcu)return none;
 if(!title_mem(panel,0x20)||LD32(panel+0x18))return none;
 uint32_t n=LD32(panel+4),vec=LD32(panel+8);if(!n||n>64||!title_mem(vec,4*n))return none;
 int side=0;for(uint32_t i=0;i<n;i++){uint32_t p=LD32(vec+4*i);if(title_panel_name(p,"HG_hero_gauge_frame"))side|=1;if(title_panel_name(p,"HG_boss_gauge_frame"))side|=2;}if(side!=1&&side!=2)return none;
 const char*prefix=side==1?"HG_hero_":"HG_boss_";
 float l=INFINITY,r=-INFINITY,t=INFINITY,b=-INFINITY;unsigned visible=0;
 for(uint32_t i=0;i<n;i++){
  uint32_t p=LD32(vec+4*i);if(!title_mem(p,0x48)||!hp_name_prefix(p,prefix)||LD32(p+0x30))return none;
  uint32_t ni=LD32(p+0x20),vi=LD32(p+0x24);if(ni>32||(ni&&!title_mem(vi,4*ni)))return none;
  for(uint32_t j=0;j<ni;j++){uint32_t o=LD32(vi+4*j);if(!title_mem(o,0x79))return none;if(!LD8(o+0x78))continue;uint32_t q=o+0x14;visible++;
   for(unsigned k=0;k<4;k++){float x=LDF32(q+20*k),y=LDF32(q+20*k+4);if(!isfinite(x)||!isfinite(y)||x<0||x>640||y<0||y>160)return none;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
  }
 }
 if(!visible||r-l<5||r-l>220||b-t<5||b-t>120||(side==1?r>320:l<320))return none;
 float lx=HudX(h,l+off),rx=HudX(h,r+off),ty=HudY(h,t),by=HudY(h,b);
 float s=fminf(1.30f,(side==1?295.f-lx:rx-345.f)/(rx-lx));s=fminf(s,(118.f-ty)/(by-ty));
 if(!isfinite(s)||s<1.05f)return none;
 return (HealthFit){s,side==1?l:r,t};
}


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

static bool title_quad_reflow(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_valid(c->ebx)||!title_mem(q,0x64))return false;
 uint32_t a=c->ebx,p=c->esi,caller=LD32(c->esp+16);if(!title_mem(p,0x48))return false;
 title_remember(a);
 /* Full-width background animation only. Never stretch the foreground logo or characters. */
 if(caller==0x6139f8u&&hp_name_prefix(p,"mm_bkg_")){for(unsigned i=0;i<4;i++){STF32(q+20*i,title_unx(LDF32(q+20*i)));STF32(q+20*i+4,title_uny(LDF32(q+20*i+4)));}return true;}
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 float nl=0,nr=0,nt=0,nb=0;
 if(caller==0x6139f8u&&title_panel_name(p,"mm_logo_medium")){float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f;float w=fminf(250.f,305.f*(291.f/244.f)/d),h=w*d/(291.f/244.f);
   nl=150.f-w*.5f;nr=150.f+w*.5f;nt=240.f-h*.5f;nb=240.f+h*.5f;}
 else if(caller==0x613a17u&&p==LD32(a+0xc0)&&title_panel_name(p,"mm_textbox_frame")){for(unsigned i=0;i<4;i++){STF32(q+20*i,-2048.f);STF32(q+20*i+4,-2048.f);}return true;}
 else if(caller==0x613a17u&&p==LD32(a+0xc4)&&title_panel_name(p,"mm_textbox_gradient")){
   if(atomic_load(&title_custom_gradient)){for(unsigned i=0;i<4;i++){STF32(q+20*i,-2048.f);STF32(q+20*i+4,-2048.f);}return true;}
   /* Fallback genuine gradient when localized font or original art unavailable. */
   nl=TITLE_LEFT-8;nr=TITLE_RIGHT+5;nt=TITLE_TOP-9;nb=TITLE_TOP+TITLE_H*TITLE_ROWS+7;
 }
 else if(caller==0x613a17u&&title_panel_name(p,"mm_textbox_outline")){for(unsigned i=0;i<4;i++){STF32(q+20*i,-2048.f);STF32(q+20*i+4,-2048.f);}return true;}
 else if(caller==0x613a2fu&&(p==LD32(a+0xb8)||p==LD32(a+0xbc))){
   /* Original two-layer slanted selection art; preserve shape, texture, z and relative outline. */
   unsigned i=LD16(a+0x104);
   if(atomic_load(&title_custom_gradient)||duo_page()!=TITLE_MAIN||title_original_slot(i)<0||i==4){for(unsigned k=0;k<4;k++){STF32(q+20*k,-2048.f);STF32(q+20*k+4,-2048.f);}return true;}
   float cy=title_row_y(i);
   uint32_t first=LD32(a+0xec),selected=LD32(a+0xec+4*i);
   float delta=LDF32(selected+0x38)-LDF32(first+0x38);if(!isfinite(delta))return false;
   nl=TITLE_LEFT+3+(l-138.f)*.54f;nr=TITLE_RIGHT-3+(r-623.f)*.54f;nt=cy-29+(t-240.f-delta)*.35f;nb=cy+29+(b-269.f-delta)*.35f;
 }else return false;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));}
 return true;
}
static float frontend_fit(uint32_t sp,float f,float available);
/* Real localized guest labels only. Unsupported character strings remain in
 * the original renderer, avoiding mistranslation or hardcoded English. */
static pthread_mutex_t title_label_lock=PTHREAD_MUTEX_INITIALIZER;
static struct {char text[64];uint64_t time;bool disabled,selected;} title_labels[6];
bool usm_title_label_read(unsigned row,char out[64],bool*disabled,bool*selected){
 if(row>=6||!out||!disabled||!selected)return false;uint64_t now=usm_now_ns();
 pthread_mutex_lock(&title_label_lock);uint64_t t=title_labels[row].time;
 bool ok=t&&now>=t&&now-t<350000000ull;
 if(ok){memcpy(out,title_labels[row].text,64);*disabled=title_labels[row].disabled;*selected=title_labels[row].selected;}
 pthread_mutex_unlock(&title_label_lock);return ok;
}
static bool title_label_capture(unsigned row,uint32_t a,uint32_t p){
 char str[64]={0};unsigned n=0;if(row>=6||!title_valid(a))return false;
 while(n<63&&p<=UINT32_MAX-n&&title_mem(p+n,1)){uint8_t b=LD8(p+n);if(!b)break;if(b<32||b>126){n=63;break;}str[n++]=(char)b;}
 bool valid=n&&n<63&&title_mem(p+n,1)&&LD8(p+n)==0;
 pthread_mutex_lock(&title_label_lock);title_labels[row].time=0;
 if(valid){memcpy(title_labels[row].text,str,64);title_labels[row].time=usm_now_ns();title_labels[row].disabled=row==0&&LD8(a+0x10a);title_labels[row].selected=LD16(a+0x104)==row;}
 pthread_mutex_unlock(&title_label_lock);return valid;
}
static bool title_text_reflow(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||!title_mem(c->esi,0x68)||LD32(c->esi)!=0x879fe0u)return false;
 uint32_t caller=LD32(sp+68),a=LD32(sp+44),p=c->esi;int row=-1;
 if(caller==0x613a47u&&title_valid(a)){
   for(unsigned i=0;i<6;i++)if(LD32(a+0xec+4*i)==p){row=(int)i;break;}
   if(row<0)return false;title_remember(a);
 }else if(caller==0x6191e8u&&title_recent()&&p==LD32(usm_title_actor+0xd0)){a=usm_title_actor;}
 else return false;
 if(row<0||row==4||title_original_slot((unsigned)row)<0||duo_page()!=TITLE_MAIN){STF32(sp+12,-2048.f);STF32(sp+16,-2048.f);return true;}
 if(title_label_capture((unsigned)row,a,LD32(sp+8))&&atomic_load(&r8_free_art_ready)){STF32(sp+12,-2048.f);STF32(sp+16,-2048.f);return true;}
 float rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32);
 if(!isfinite(rawx)||!isfinite(rawy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy))return false;
 float f=frontend_fit(sp,1.90f,246.f);
 /* Original alignment comes from FEText's actual raw anchor, not a new text renderer. */
 STF32(sp+12,title_unx((TITLE_LEFT+18.f)+(x-rawx)*f));
 STF32(sp+16,title_uny(title_row_y((unsigned)row)+(y-rawy)*f));
 STF32(sp+28,sx*f);STF32(sp+32,sy*f);return true;
}

static bool load_recent(void);
static bool pcopt_live(void);
static bool tutorial_recent(void);
static bool profile_recent(void);
static bool pause_recent(void);
void f_594df0(Ctx* c) {
    menu_trace_frontend(c);
  /* the menu system's draw; FusionFix's pillarbox masks run just before the calls at 6191ee and 60c102 */
    uint32_t ra = LD32(c->esp);
    if(ra==0x6191f3u||ra==0x60c107u)usm_touch_mark_native_menu();
    Hud h;
    if ((ra == 0x6191f3u || ra == 0x60c107u) && !title_recent() && !profile_recent() && !pause_recent() && !load_recent() && !pcopt_live() && !tutorial_recent() && !usm_loading_active() && !usm_press_start_active() && HUD_BB(h)) {
        /* animated menu panels extend outside the canvas: mask that above the menu, below the cursor (depth 0) */
        uint32_t sp = c->esp;
        side_bars(c, &h, 0.5f);
        c->esp = sp;
    }
    fo_594df0(c);
}

#define QUAD_N 25  /* 0x64 bytes */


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


/* Host-verified actual original startup/pre-main art calls, distinct from
   loading_bkg and the later stable title actor. */
static bool r8_pre_main_panel(uint32_t p,uint32_t caller){
 if(caller!=0x622ce7u)return false;
 return title_panel_name(p,"mm_pre_main_screen_01")||
 title_panel_name(p,"mm_pre_main_screen_02")||
 title_panel_name(p,"mm_pre_main_screen_03")||
 title_panel_name(p,"mm_pre_main_screen_04");
}
static bool r8_early_background(uint32_t p,uint32_t caller){
 return (caller==0x622ce7u||caller==0x61329cu)&&hp_name_prefix(p,"mm_bkg_");
}
static void title_original_77afe0(Ctx* c) {
    menu_trace_quad(c);
      /* ListAddQuad(const NGLQuad*), cdecl */
    uint32_t sp = c->esp, ra = LD32(sp), q = LD32(sp + 4);
    Hud h;
    if (!q || !HUD_BB(h)) { fo_77afe0(c); return; }

    uint32_t save[QUAD_N];
    for (int i = 0; i < QUAD_N; i++) save[i] = LD32(q + 4 * i);
    int restore = 1;

    if (ra == 0x521810u) {  /* ListAddScreenQuad: motion blur samples the whole picture */
        for (int i = 0; i < 4; i++) {
            STF32(q + 20 * i, UnX(&h, LDF32(q + 20 * i)));
            STF32(q + 20 * i + 4, UnY(&h, LDF32(q + 20 * i + 4)));
        }
    } else if(ra==0x6160ccu&&title_mem(sp,20)&&r8_early_background(c->esi,LD32(sp+16))&&!title_panel_name(c->esi,"mm_bkg_white_01")){
        /* Only the original animated scenery layers, not the logo composite. */
        for(unsigned i=0;i<4;i++){STF32(q+20*i,UnX(&h,LDF32(q+20*i)));STF32(q+20*i+4,UnY(&h,LDF32(q+20*i+4)));}
    } else if (ra == 0x629daeu) {  /* ListAddMovieQuad: the whole movie at its own aspect, filling the screen */
        uint32_t mw = 0, mh = 0;
        usm_movie_size(&mw, &mh);
        double src = mw && mh ? (double)mw / mh : 4.0 / 3.0, screen = h.d * (4.0 / 3.0), area = screen;
        double sx = fmin(1.0, area / screen) * fmin(1.0, src / area);
        double sy = fmin(1.0, screen / area) * fmin(1.0, area / src);
        sx /= h.sx;  /* the movie matrix already holds the canvas fit: replace it rather than fit twice */
        sy /= h.sy;
        for (int i = 0; i < 4; i++) {
            STF32(q + 20 * i, (float)(320.0 + (LDF32(q + 20 * i) - 320.0) * sx));
            STF32(q + 20 * i + 4, (float)(240.0 + (LDF32(q + 20 * i + 4) - 240.0) * sy));
        }
    } else {
        if (ra == 0x594e58u) STF32(q + 0x50, 0.0f);  /* the cursor: NGL sorts by depth, keep it in front of the masks */
        float left = LDF32(q), right = left, top = LDF32(q + 4), bottom = top;
        for (int i = 0; i < 4; i++) {
            float x = LDF32(q + 20 * i), y = LDF32(q + 20 * i + 4);
            left = fminf(left, x), right = fmaxf(right, x), top = fminf(top, y), bottom = fmaxf(bottom, y);
        }
        int rectangle = 1;
        for (int i = 0; i < 4; i++) {
            float x = LDF32(q + 20 * i), y = LDF32(q + 20 * i + 4);
            if (!((x == left || x == right) && (y == top || y == bottom))) rectangle = 0;
        }
        /* PanelQuad can inset its top-left corner by one canvas pixel: still a screen-sized overlay */
        int fullscreen = rectangle && left <= 1.0f && right >= 639.0f && top <= 1.0f && bottom >= 479.0f;
        uint32_t tex = LD32(q + 0x60), blend = LD32(q + 0x58);
        int solid = !tex || tex == LD32(WHITE_TEXTURE);
        int effect = blend == 3 || blend == 4 || blend == 6 || blend == 7 || blend == 8;  /* additive/subtractive: a flash must not get bars */
        if (fullscreen && (solid || effect)) {
            for (int i = 0; i < 4; i++) {  /* fades, flashes, loading screens cover the whole back buffer */
                float x = LDF32(q + 20 * i), y = LDF32(q + 20 * i + 4);
                STF32(q + 20 * i, UnX(&h, x == left ? fminf(left, 0.0f) : fmaxf(right, 640.0f)));
                STF32(q + 20 * i + 4, UnY(&h, y == top ? fminf(top, 0.0f) : fmaxf(bottom, 480.0f)));
            }
        } else if (fullscreen && tex) {
            /* artwork keeps its aspect; the unused screen area is covered. add_quad_orig leaves our esp as it found it */
            float z = LDF32(q + 0x50);
            if(!(ra==0x6160ccu&&title_mem(sp,20)&&(title_panel_name(c->esi,"loading_bkg")||r8_pre_main_panel(c->esi,LD32(sp+16)))&&r8_loading_extend(c,&h,q,left,right,top,bottom)))side_bars(c,&h,z);
            c->esp = sp;
            restore = 0;  /* the quad itself is untouched */
         } else if(health_fit.s>1.f){
            for(int i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
                STF32(q+20*i,health_fit.x+(x-health_fit.x)*health_fit.s+g_woff);
                STF32(q+20*i+4,health_fit.y+(y-health_fit.y)*health_fit.s);}
        } else if (g_woff != 0.0f || g_radar_yoff != 0.0f) {
            for (int i = 0; i < 4; i++) {STF32(q + 20 * i, LDF32(q + 20 * i) + g_woff); STF32(q + 20 * i + 4, LDF32(q + 20 * i + 4) + g_radar_yoff);}
        }
    }
    fo_77afe0(c);
    if (restore) for (int i = 0; i < QUAD_N; i++) ST32(q + 4 * i, save[i]);
}

static void title_original_779c40(Ctx* c) {
    menu_trace_ngl_text(c);
      /* ListAddString(font, text, x, y, z, color, scaleX, scaleY), cdecl */
    uint32_t sp = c->esp;
    Hud h;
    if ((g_woff != 0.0f || g_radar_yoff != 0.0f) && HUD_BB(h)) {STF32(sp + 12, LDF32(sp + 12) + g_woff);STF32(sp + 16,LDF32(sp + 16)+g_radar_yoff);}
    fo_779c40(c);
}

static bool title_mem(uint32_t a,size_t n);
static bool tutorial_mesh_reflow(Ctx*c,uint32_t m);

#if defined(__APPLE__) && defined(USM_DUO_EXPERIMENTAL)
/* Runtime f_76e050 overrides the recompiler weak dispatch stub; use its
   genuine fo_76e050 body. f_772810 is renamed only in the private AOT
   copy after exact symbol/relocation validation. */
#define __real_f_76e050 fo_76e050
#define __wrap_f_76e050 f_76e050
#define __real_f_772810 r_772810
#define __wrap_f_772810 f_772810
#endif
static _Atomic uint32_t remote_probe_mesh,remote_probe_palette,remote_probe_n;
static bool remote_mesh_probe_on(void){
#if defined(__APPLE__)
 extern int duo_role(void);return duo_role()!=0;
#else
 const char*s=getenv("USM_REMOTE_MESH_TRACE");return s&&*s=='1';
#endif
}
static void remote_mesh_probe(Ctx*c){
 if(!remote_mesh_probe_on())return;
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x4f9bb8u)return;
 uint32_t world=LD32(0x95c770u);if(!title_mem(world,0x234))return;
 uint32_t hero=LD32(world+0x230u);if(c->esi!=hero||!title_mem(hero,0x90))return;
 uint32_t mesh=LD32(sp+4),matrix=LD32(sp+8),params=LD32(sp+12),shader=LD32(sp+16);
 if(matrix!=LD32(hero+0x14)||!title_mem(mesh,0x40)||!title_mem(matrix,64)||!title_mem(params,32))return;
 uint32_t name=LD32(mesh);if(!title_mem(name,32))return;
 uint32_t id=LD32(name),flags=LD32(params),n=LD32(params+4),palette=LD32(params+8),meshbones=LD32(mesh+0x10),bind=LD32(mesh+0x14),sections=LD32(mesh+8);
 bool skin=false;const uint32_t seeds[]={0xeef8a4b7u,0x9ce9e726u,0x30cc68e3u,0xa33ea207u};
 for(unsigned i=0;i<4;i++)if(id>=seeds[i]&&id-seeds[i]<=2)skin=true;
 if(!skin||!(flags&4))return;
 atomic_store(&remote_probe_mesh,mesh);atomic_store(&remote_probe_palette,palette);atomic_store(&remote_probe_n,n);
 uint64_t now=usm_now_ns();static uint64_t last;static unsigned logs;if(logs>=120||now<last||now-last<100000000ull)return;last=now;++logs;
 bool valid=n&&n<=128&&meshbones&&meshbones<=128&&title_mem(palette,(size_t)n*64)&&title_mem(bind,(size_t)meshbones*64);
 uint64_t pose=1469598103934665603ull,rig=1469598103934665603ull;unsigned finite=0;
 if(valid){for(unsigned i=0;i<n*16;i++){float x=LDF32(palette+4*i);if(isfinite(x)&&fabsf(x)<100000.f)finite++;pose^=LD32(palette+4*i);pose*=1099511628211ull;}
  for(unsigned i=0;i<meshbones*16;i++){rig^=LD32(bind+4*i);rig*=1099511628211ull;}}
 if(valid){
  static unsigned captured;static uint64_t captime;
  if(captured<6&&(!captime||now-captime>=900000000ull)){
   captime=now;unsigned sample=captured++;
   char line[768];int z=snprintf(line,sizeof line,"[REMOTEPOSE] sample=%u bone=-1",sample);for(unsigned i=0;i<16&&z>0&&z<(int)sizeof(line);i++)z+=snprintf(line+z,sizeof(line)-z," %.9g",(double)LDF32(matrix+4*i));vlog("%s\n",line);
   for(unsigned bone=0;bone<n;bone++){z=snprintf(line,sizeof line,"[REMOTEPOSE] sample=%u bone=%u",sample,bone);for(unsigned i=0;i<16&&z>0&&z<(int)sizeof(line);i++)z+=snprintf(line+z,sizeof(line)-z," %.9g",(double)LDF32(palette+64*bone+4*i));vlog("%s\n",line);}
  }
 }
 vlog("[REMOTEMESH] hero=%08x vt=%08x mesh=%08x id=%08x flags=%08x count=%u meshcount=%u sections=%u shader=%08x validate=%u finite=%u/%u pose=%016llx rig=%016llx pos %.3f %.3f %.3f palette0 %.3f %.3f %.3f %.3f\n",hero,LD32(hero),mesh,id,flags,n,meshbones,sections,shader,valid,finite,valid?n*16:0,(unsigned long long)pose,(unsigned long long)rig,(double)LDF32(matrix+48),(double)LDF32(matrix+52),(double)LDF32(matrix+56),valid?(double)LDF32(palette+48):0.,valid?(double)LDF32(palette+52):0.,valid?(double)LDF32(palette+56):0.,valid?(double)LDF32(palette+60):0.);
}
#if !defined(__APPLE__) || defined(USM_DUO_EXPERIMENTAL)
extern void __real_f_772810(Ctx*c);
static unsigned peer_palette_tag(uint32_t p);
static void peer_gpu_generation(uint32_t p,uint32_t tls,uint32_t nth);
static void remote_matrix(uint32_t p,float m[16]){for(unsigned i=0;i<16;i++)m[i]=LDF32(p+4*i);}
/* Original f4139a0 direction ignores input w; f414360 point adds translation regardless of homogeneous w. */
static void remote_mul(const float*a,const float*b,float*out){for(unsigned r=0;r<4;r++)for(unsigned c=0;c<4;c++){out[4*r+c]=r==3?b[12+c]:0.f;for(unsigned k=0;k<3;k++)out[4*r+c]+=a[4*r+k]*b[4*k+c];}}
void __wrap_f_772810(Ctx*c){
 uint32_t node=0,remap=0,mesh=0,params=0,n=0,ids=0,cap=0,first=0,palette=0,bind=0;bool match=false;uint64_t hash=1469598103934665603ull;unsigned max=0;
 if(remote_mesh_probe_on()&&title_mem(c->esp,16)){
  first=LD32(c->esp+4);node=LD32(c->esp+8);remap=LD32(c->esp+12);
  if(title_mem(node,0x98)&&title_mem(remap,16)){
   mesh=LD32(node+0x88);params=LD32(node+0x90);n=LD32(remap+8);ids=LD32(remap+0xc);cap=atomic_load(&remote_probe_n);
   if(mesh==atomic_load(&remote_probe_mesh)&&title_mem(mesh,0x40)&&title_mem(params,32)&&LD32(params)==0x44&&LD32(params+8)==atomic_load(&remote_probe_palette)&&n&&n<=32&&cap&&cap<=128&&title_mem(ids,n*2)){
    palette=LD32(params+8);bind=LD32(mesh+0x14);
    for(unsigned i=0;i<n;i++){unsigned k=LD16(ids+i*2);if(k>max)max=k;hash^=k;hash*=1099511628211ull;}
    match=max<cap&&title_mem(palette,(size_t)cap*64)&&title_mem(bind,(size_t)cap*64);
   }
  }
 }
 unsigned peer=title_mem(node,0x98)&&title_mem(params,32)&&LD32(params)==0x44&&LD32(params+4)==66&&n&&n<=20&&title_mem(ids,n*2)?peer_palette_tag(LD32(params+8)):0;
 uint32_t pp=peer?LD32(params+8):0;
 __real_f_772810(c);
 if(peer||match){extern void duo_next(int);duo_next(peer?(int)peer:1);} if(peer){static _Atomic unsigned total;unsigned t=atomic_fetch_add(&total,1)+1;peer_gpu_generation(pp,c->tls[0],t);if(t<=20||t%100==0)vlog("[PEERGPU] consumed=%u palette=%08x section_bones=%u first=%u\n",t,pp,n,first);}
 if(match&&title_mem(node+0x80,4)&&title_mem(LD32(node+0x80),64)&&title_mem(0x972b20u,n*48)){
  float inv[16],root[16],product[16],err=0.f,invErr=0.f;remote_matrix(LD32(node+0x80),inv);remote_matrix(node,root);remote_mul(root,inv,product);
  for(unsigned i=0;i<16;i++)if(i%4!=3){float d=fabsf(product[i]-(i%5==0?1.f:0.f));if(d>invErr)invErr=d;}
  for(unsigned i=0;i<n;i++){unsigned k=LD16(ids+2*i);float a[16],b[16],tmp[16],expected[16];remote_matrix(bind+k*64,a);remote_matrix(palette+k*64,b);remote_mul(a,b,tmp);remote_mul(tmp,inv,expected);
   for(unsigned col=0;col<3;col++)for(unsigned row=0;row<4;row++){float d=fabsf(expected[4*row+col]-LDF32(0x972b20u+48*i+4*(4*col+row)));if(d>err)err=d;}}
  static uint64_t seen[32];static unsigned used;bool dup=false;for(unsigned i=0;i<used;i++)if(seen[i]==hash)dup=true;
  if(!dup&&used<32){seen[used++]=hash;if(used<=2){unsigned k=LD16(ids);float a[16],b[16],tmp[16],expected[16];remote_matrix(bind+k*64,a);remote_matrix(palette+k*64,b);remote_mul(a,b,tmp);remote_mul(tmp,inv,expected);vlog("[REMOTEVSAMPLE] bone=%u rootW %.4f invW %.4f worldW %.4f bindW %.4f expect %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f actual %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f | %.5f %.5f %.5f %.5f\n",k,(double)root[15],(double)inv[15],(double)b[15],(double)a[15],(double)expected[0],(double)expected[4],(double)expected[8],(double)expected[12],(double)expected[1],(double)expected[5],(double)expected[9],(double)expected[13],(double)expected[2],(double)expected[6],(double)expected[10],(double)expected[14],(double)LDF32(0x972b20u),(double)LDF32(0x972b24u),(double)LDF32(0x972b28u),(double)LDF32(0x972b2cu),(double)LDF32(0x972b30u),(double)LDF32(0x972b34u),(double)LDF32(0x972b38u),(double)LDF32(0x972b3cu),(double)LDF32(0x972b40u),(double)LDF32(0x972b44u),(double)LDF32(0x972b48u),(double)LDF32(0x972b4cu));}vlog("[REMOTEUPLOAD] start=%u count=%u max=%u cap=%u hash=%016llx root_inverse_err=%.7g vs_mat_err=%.7g\n",first,n,max,cap,(unsigned long long)hash,(double)invErr,(double)err);}
 }
}
#endif


#if !defined(__APPLE__) || defined(USM_DUO_EXPERIMENTAL)
extern bool livePoseTick(unsigned,uint64_t,uint64_t,const float*,const float (*)[16]);
extern unsigned live_remote_slots(void);
extern bool live_pose_sample(unsigned,uint64_t,float*,float (*)[16],unsigned*);
extern bool live_pose_name(unsigned,char[32]);
#include "web_capture.h"
#include "remote_web.h"
extern void live_web_source(const WebPath*);
extern bool live_web_sample_slot(unsigned,unsigned,uint64_t,const float*,WebPath*);
static bool web_read_guest(void*opaque,uint32_t addr,void*out,size_t n){(void)opaque;if(!title_mem(addr,n))return false;memcpy(out,H(addr),n);return true;}

#define PEER_SLOTS 256u
#define PEER_SLOT 4352u
static _Atomic uint32_t peer_base,peer_slots,peer_epoch;
static _Atomic uintptr_t peer_owner_ctx;
static bool peer_diag_on(void);
static _Atomic unsigned peer_life[PEER_SLOTS],peer_tags[PEER_SLOTS];
static uint32_t peer_slot_epoch[PEER_SLOTS],peer_slot_tls[PEER_SLOTS];
extern void __real_f_76e050(Ctx*c);
void __wrap_f_76e050(Ctx*c){
 uint32_t tls=c->tls[0];uint32_t prev=title_mem(tls,4)?LD32(tls):0;
 __real_f_76e050(c);
 uint32_t now=title_mem(tls,4)?LD32(tls):0;
 uint32_t e=atomic_fetch_add(&peer_epoch,1)+1;
 if(atomic_load(&peer_owner_ctx)==(uintptr_t)c){extern void live_pulse(uint64_t);live_pulse(usm_now_ns());}
 if(now<prev&&tls&&atomic_load(&peer_owner_ctx)==(uintptr_t)c){
  for(unsigned j=0;j<atomic_load(&peer_slots);j++){
   if(atomic_load(&peer_life[j])==2&&peer_slot_tls[j]==tls&&e-peer_slot_epoch[j]>=3)
    atomic_store(&peer_life[j],3);
  }
 }
 if(peer_diag_on()&&e<=20)vlog("[PEERGEN] epoch=%u tls=%08x cursor=%08x->%08x\n",e,tls,prev,now);
}

static bool peer_diag_on(void){
#if defined(__APPLE__)
 extern int duo_role(void);return duo_role()!=0;
#else
 const char*s=getenv("USM_REMOTE_PEER_DIAG");return s&&*s=='1';
#endif
}
static void peer_gpu_generation(uint32_t p,uint32_t tls,uint32_t nth){
 uint32_t base=atomic_load(&peer_base),idx=(p-base-128u)/PEER_SLOT;
 if(idx>=atomic_load(&peer_slots)||idx>=PEER_SLOTS)return;
 if(peer_slot_tls[idx]!=tls||peer_slot_epoch[idx]!=atomic_load(&peer_epoch)){
  vlog("[FENCE] mismatch slot=%u\n",idx);atomic_store(&peer_life[idx],4);
 }else if(atomic_load(&peer_life[idx])==1)atomic_store(&peer_life[idx],2);
 if(nth<=20||nth%100==0)vlog("[PEERLIFE] slot=%u submit_epoch=%u observed_epoch=%u tls=%08x/%08x\n",idx,peer_slot_epoch[idx],atomic_load(&peer_epoch),peer_slot_tls[idx],tls);
}
static unsigned peer_palette_tag(uint32_t p){
 uint32_t base=atomic_load(&peer_base),n=atomic_load(&peer_slots);
 if(!base||p<base+128u||p-base-128u>=PEER_SLOT*n||(p-base-128u)%PEER_SLOT)return 0;
 unsigned tag=atomic_load(&peer_tags[(p-base-128u)/PEER_SLOT]);return tag>=2&&tag<=3?tag:0;
}
static void peer_diag_submit(Ctx*c){
 if(title_mem(c->esp,20)&&LD32(c->esp)==0x4f9bb8u&&title_mem(LD32(0x95c770u),0x234)&&c->esi==LD32(LD32(0x95c770u)+0x230)){
  static unsigned traces;
  if(++traces%160==0){uint32_t m=LD32(c->esp+4),p=LD32(c->esp+12),g=LD32(0x968518u);
   if(title_mem(m,32)&&title_mem(LD32(m),4)&&title_mem(p,16)&&title_mem(g,0x44))
    vlog("[SOURCE] id=%x flags=%x ctl=%d modal=%d/%d/%d mgr=%x/%x scene=%d/%d\n",LD32(LD32(m)),LD32(p),usm_pad_context_mode(),pause_recent(),tutorial_recent(),usm_loading_active(),LD32(g+0x3c),LD32(g+0x40),LD8(0x96ff99u),LD8(0x96ff9au));
  }
 }
 extern int duo_role(void);extern bool live_objectives_enabled(void);extern void dr_obj_solo_pose(const float*,uint64_t);bool duo=duo_role()!=0;if((!duo&&!live_objectives_enabled())||(duo&&(!peer_diag_on()||!remote_mesh_probe_on()))||!usm_free_mode_active()||usm_pad_context_mode()!=USM_TOUCH_WORLD||usm_loading_active()||tutorial_recent()||pause_recent()||title_recent()||profile_recent())return;
 if(LD8(0x96ff99u)||LD8(0x96ff9au))return;
 uint32_t mgr=LD32(0x968518u);if(!title_mem(mgr,0x44)||LD32(mgr+0x3c)||LD32(mgr+0x40))return;
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x4f9bb8u)return;
 uint32_t w=LD32(0x95c770u);if(!title_mem(w,0x234))return;
 uint32_t hero=LD32(w+0x230u),mesh=LD32(sp+4),matrix=LD32(sp+8),params=LD32(sp+12);
 if(c->esi!=hero||!title_mem(hero,0x90)||LD32(hero)!=0x8846d0u||matrix!=LD32(hero+0x14)||!title_mem(matrix,64)||!title_mem(mesh,0x40)||!title_mem(params,32))return;
 uint32_t name=LD32(mesh);if(!title_mem(name,32)||LD32(name)-0xeef8a4b7u>2u||LD32(mesh+0x10)!=66||LD32(mesh+8)!=(LD32(name)==0xeef8a4b7u?10u:LD32(name)==0xeef8a4b8u?15u:6u)||LD32(params)!=0x44||LD32(params+4)!=66)return;
 if(!duo){float pos[3]={LDF32(matrix+48),LDF32(matrix+52),LDF32(matrix+56)};dr_obj_solo_pose(pos,usm_now_ns());return;}
 uint32_t bind=LD32(mesh+0x14);if(!title_mem(bind,66*64))return;

 static uint32_t lastLod;
 if(lastLod!=LD32(name)){lastLod=LD32(name);vlog("[LOD] %08x\n",lastLod);}
 uint64_t rig=0xeef8a4b7u;
 for(unsigned i=0;i<66*16;i++)if(i%4!=3){float v=LDF32(bind+4*i);if(!isfinite(v)||fabsf(v)>100)return;rig^=(uint32_t)lrintf(v*1024.f);rig*=1099511628211ull;}
 uint32_t live=LD32(params+8);if(!title_mem(live,66*64))return;
 uintptr_t owner=atomic_load(&peer_owner_ctx);if(!owner){uintptr_t empty=0;atomic_compare_exchange_strong(&peer_owner_ctx,&empty,(uintptr_t)c);owner=atomic_load(&peer_owner_ctx);}if(owner!=(uintptr_t)c)return;
 static bool started,attempted,reportedStop;static uint64_t start;static float anchor[3];static uint32_t initialHero;
 float x=LDF32(matrix+48),y=LDF32(matrix+52),z=LDF32(matrix+56);
 if(!isfinite(x)||!isfinite(y)||!isfinite(z)||fabsf(x)>1000||fabsf(z)>1000)return;
 if(!started){if(attempted||y<0.f||y>1.5f)return;attempted=true;void*p=guest_alloc(PEER_SLOT*PEER_SLOTS+63u);if(!p)return;uint32_t raw=GA(p);if(raw>0x7fffffc0u)return;uint32_t a=(raw+63u)&~63u;if(!title_mem(a,PEER_SLOT*PEER_SLOTS))return;atomic_store(&peer_base,a);started=true;start=usm_now_ns();initialHero=hero;anchor[0]=x+2.35f;anchor[1]=y;anchor[2]=z+1.35f;}
 if(hero!=initialHero)return;
 uint64_t now=usm_now_ns();
 unsigned sample=0;float src[16],local[66][16],dst[16],other[66][16];
 memcpy(src,H(matrix),64);memcpy(local,H(live),sizeof local);
 for(int j=3;j<16;j+=4){src[j]=(j==15);for(int k=0;k<66;k++)local[k][j]=(j==15);}
 uint32_t ctl=LD32(hero+0x8c);unsigned swing=0;
 if(title_mem(ctl,16)&&LD32(ctl)==0x87ead8u&&LD32(0x87ead8u+0x44)==0x449a70u)swing=LD32(ctl+12)==3;
 WebPath native_web=web_guest_capture(web_read_guest,NULL,swing!=0,src+12);live_web_source(&native_web);
 if(!livePoseTick(swing,rig,now,src,local))return;
 /* Only the negotiated, authenticated transport can return eligible slots.
    Current Duo returns exactly one; full-rig three-player mode stays locked. */
 unsigned mask=live_remote_slots(),channel=0;
 for(unsigned source=0;source<3;source++)if(mask&(1u<<source)){
 unsigned remote_channel=channel++;
 if(remote_channel>=2||!live_pose_sample(source,now,dst,other,&sample))continue;
 char peerName[32];extern void duo_remote_name_slot(unsigned,const char*);
 if(live_pose_name(source,peerName))duo_remote_name_slot(remote_channel,peerName);
 WebPath remote_web;
 if(live_web_sample_slot(source,sample,now,dst+12,&remote_web))
  remote_web_submit_slot(remote_channel,c,&remote_web,dst+12,sample,swing!=0);

 static unsigned submits,reused,skips,head;
 unsigned i=head;
 for(unsigned tries=0;tries<PEER_SLOTS;tries++,i=(i+1)%PEER_SLOTS){
  unsigned state=atomic_load(&peer_life[i]);
  if(state==0||(state==3&&peer_slot_tls[i]==c->tls[0]))break;
 }
 if(atomic_load(&peer_life[i])!=0&&(atomic_load(&peer_life[i])!=3||peer_slot_tls[i]!=c->tls[0])){
  if(++skips%100==1)vlog("[FENCE] exhausted=%u\n",skips);continue;
 }
 head=(i+1)%PEER_SLOTS;
 if(atomic_exchange(&peer_life[i],1)==3)reused++;
 if(++submits%200==0)vlog("[FENCE] sent=%u reused=%u skips=%u\n",submits,reused,skips);
 extern void duo_points_slot(unsigned,const float*,const float*);duo_points_slot(remote_channel,src,dst);
 float *xyz=dst+12;
 uint32_t slot=atomic_load(&peer_base)+i*PEER_SLOT,palette=slot+128;
 memset(H(slot),0,PEER_SLOT);
 memcpy(H(slot),dst,64);
 ST32(slot+64,0x44);ST32(slot+68,66);ST32(slot+72,palette);
 memcpy(H(palette),other,sizeof other);
 peer_slot_epoch[i]=atomic_load(&peer_epoch);peer_slot_tls[i]=c->tls[0];atomic_store(&peer_tags[i],remote_channel+2);
 if(i>=atomic_load(&peer_slots))atomic_store(&peer_slots,i+1);
 /* Same game-thread Ctx via original guest_call. Saves/restores regs;
    sentinel RA means hook won't recur. Fourth arg zero invokes original
    default shader 0x971e80; no borrowed local per-frame shader pointer.
    All peer buffers immutable until exit. */
 uint32_t args[4]={mesh,slot,slot+64,0};guest_call(0x770360u,4,args);
 if(i<4||i%30==0)vlog("[PEERDIAG] submit=%u sample=%u root=%.3f %.3f %.3f local=%.3f %.3f %.3f palette=%08x mesh=%08x\n",i,sample,(double)xyz[0],(double)xyz[1],(double)xyz[2],(double)x,(double)y,(double)z,palette,mesh);
 }
}
#endif

void f_770360(Ctx* c) {
    menu_trace_mesh(c);
    remote_mesh_probe(c);
#if !defined(__APPLE__) || defined(USM_DUO_EXPERIMENTAL)
    peer_diag_submit(c);
#endif
      /* ListAddMesh(mesh, matrix, params, shaderParams), cdecl */
    uint32_t sp = c->esp, ra = LD32(sp), mesh = LD32(sp + 4), m = LD32(sp + 8);
    if(ra==0x615f9eu&&title_mem(m,64)){
        uint32_t saved[16];for(unsigned i=0;i<16;i++)saved[i]=LD32(m+4*i);
        if(tutorial_mesh_reflow(c,m)){fo_770360(c);for(unsigned i=0;i<16;i++)ST32(m+4*i,saved[i]);return;}
    }

    Hud h;
    if (!m || !HUD_BB(h)) { fo_770360(c); return; }
    if (ra == 0x615f9eu && (g_woff != 0.0f || g_radar_yoff != 0.0f)) { STF32(m + 48, LDF32(m + 48) + g_woff); STF32(m + 52,LDF32(m+52)+g_radar_yoff); }  /* a panel's mesh: its matrix is a temporary */
    uint32_t name = mesh ? LD32(mesh) : 0;
    if (!name || LD32(name) != 0x382C7DCBu) { fo_770360(c); return; }  /* fx_cam_flash000 */
    /* the scripted camera flash is a world-space plane: widen its camera-right axis by the Hor+ factor (the up axis x 1) */
    float save[3];
    for (int i = 0; i < 3; i++) save[i] = LDF32(m + 4 * i), STF32(m + 4 * i, save[i] * h.d);
    fo_770360(c);
    for (int i = 0; i < 3; i++) STF32(m + 4 * i, save[i]);
}

/* ---- comic panels ---- */
static int has_comic_artwork(uint32_t panel) {
    int art = 0;
    for (uint32_t comp = LD32(panel + 0x60); comp; comp = LD32(comp + 4)) {
        uint32_t vt = LD32(comp);
        if (LD32(vt + 20) == COMIC_CAMERA) return 0;  /* mixed panels keep their native composition */
        if (vt == COMIC_TEX_VT) {
            uint32_t tex = LD32(comp + 0x28);
            if (tex && tex != LD32(WHITE_TEXTURE)) art = 1;
        }
    }
    return art;
}

void f_743440(Ctx* c) {  /* DrawComicPanel(this = panel, float** renderInfo), thiscall */
    uint32_t panel = c->ecx, info = ARG(1);
    Hud h;
    if (!panel || !info || !HUD_BB(h) || !has_comic_artwork(panel)) { fo_743440(c); return; }
    uint32_t m = LD32(info);
    if(tutorial_recent()&&title_mem(panel,0x68)&&title_mem(m,64)){float w=LDF32(panel+0x44),hh=LDF32(panel+0x48),cx=LDF32(m+48),ax=LDF32(m),ay=LDF32(m+16);float extent=.5f*(fabsf(ax)*w+fabsf(ay)*hh);if(isfinite(extent)&&isfinite(cx)&&w>0&&w<2000&&hh>0&&hh<2000&&(cx+extent<-2.f||cx-extent>642.f)){static unsigned n;if(n++<16){uint32_t art=0,comp=LD32(panel+0x60);for(unsigned i=0;i<32&&title_mem(comp,0x2c);i++,comp=LD32(comp+4))if(LD32(comp)==COMIC_TEX_VT){art=LD32(comp+0x28);break;}vlog("[R8] outgoing comic candidate panel=%08x art=%08x raw x %.1f..%.1f, w %.1f h %.1f\n",panel,art,(double)(cx-extent),(double)(cx+extent),(double)w,(double)hh);}}}
    float save[16];
    for (int i = 0; i < 16; i++) save[i] = LDF32(m + 4 * i);
    scale_ui_matrix(&h, m);
    STF32(m + 48, HudX(&h, save[12]));  /* comic transforms are in canvas pixels, not clip space */
    STF32(m + 52, HudY(&h, save[13]));
    fo_743440(c);
    for (int i = 0; i < 16; i++) STF32(m + 4 * i, save[i]);
}

/* ---- widgets anchored to the left or right edge of the HUD width ---- */
static float edge_offset(const Hud* h, float left, float right) {
    /* only layouts confined to one side of the original HUD move; anything reaching the middle stays centred */
    if (!isfinite(left) || !isfinite(right) || left > right) return 0.0f;
    if (right < 304.0f) return -h->off;
    if (left > 336.0f) return h->off;
    return 0.0f;
}

static float panel_edge_offset(const Hud* h, uint32_t panel) {
    if (!panel) return 0.0f;
    float left = INFINITY, right = -INFINITY;
    /* PanelFile: mVector<PanelQuad> at +0 (x at +0x14 of each) and mVector<FEText> at +0x14 (x at +0x34): logical anchors */
    static const uint32_t vec[2][2] = {{0x00, 0x14}, {0x14, 0x34}};
    for (int k = 0; k < 2; k++) {
        uint32_t count = LD32(panel + vec[k][0] + 4), objs = LD32(panel + vec[k][0] + 8);
        for (uint32_t i = 0; objs && i < count; i++) {
            uint32_t o = LD32(objs + 4 * i);
            if (!o) continue;
            float x = LDF32(o + vec[k][1]);
            if (!isfinite(x)) return 0.0f;
            left = fminf(left, x), right = fmaxf(right, x);
        }
    }
    return edge_offset(h, left, right);
}

/* the widget's draw runs with g_woff set */
#define WITH_OFFSET(fn, off_expr)             \
    do {                                      \
        float saved_ = g_woff;                \
        g_woff = (off_expr);                  \
        fn(c);                                \
        g_woff = saved_;                      \
    } while (0)

void f_61a3a0(Ctx* c) {  /* DrawHealth(this = widget), thiscall */
    uint32_t w = c->ecx;
    Hud h;
    if (!w || !HUD_BB(h)) { fo_61a3a0(c); return; }
    int32_t index = (int32_t)LD32(w + 0x38);
    if (index < 0 || index >= (int32_t)LD32(w + 0x34)) { fo_61a3a0(c); return; }
    uint32_t panel = LD32(w + 4 * (uint32_t)index);
    if (!panel) { fo_61a3a0(c); return; }
    float off=panel_edge_offset(&h,panel);HealthFit prior=health_fit;health_fit=health_layout(&h,panel,LD32(c->esp),off);WITH_OFFSET(fo_61a3a0,off);health_fit=prior;
}

#include "combat_cue.h"
static bool radar_cue_read(void*opaque,uint32_t addr,void*out,uint32_t n){(void)opaque;if(!title_mem(addr,n))return false;memcpy(out,H(addr),n);return true;}
void f_641990(Ctx* c) {  /* DrawRadar(this = widget), thiscall */
    uint32_t w = c->ecx;
    Hud h;
    if (!w || !HUD_BB(h)) { fo_641990(c); return; }
    uint32_t anim = LD32(w + 0x3A0);
    if (!LD8(w + 0x3A8) && !(anim && LD8(anim + 0x2D))) { fo_641990(c); return; }
    if(usm_pad_context_mode()==USM_TOUCH_WORLD&&usm_combat_cue(radar_cue_read,NULL,NULL)==USM_CUE_PRIOR_ATTACKER_NEAR)usm_pad_observe_combat(true);
    uint32_t panel = LD32(w + 0x39C);
    float off = !panel ? 0.0f : (LDF32(panel + 0x14) < 320.0f ? -h.off : h.off);  /* PanelQuad::GetCenterX */
    /* Move the complete original bottom-right widget, including viewport and
       compass quads, into a reserved upper-right HUD region. Use the actual
       original frame bounds, not an arbitrary screen translation. */
    float previous=g_radar_yoff;g_radar_yoff=0;
    if(panel&&title_mem(panel,0x1c)){
      /* Actual original native PanelQuad anchor was measured in this game:
         +14/+18 are center (512,380), NOT a packed vertex array. The radar's
         exact callsite also translates its own viewport and compass quads. */
      float cx=LDF32(panel+0x14),cy=LDF32(panel+0x18);
      if(isfinite(cx)&&isfinite(cy)&&cx>400.f&&cx<640.f&&cy>300.f&&cy<460.f){g_radar_yoff=UnY(&h,usm_r11_radar_center(usm_layout_radar_center()))-cy;}
#ifdef USM_HOST
      static unsigned count;if(count++<8)vlog("[R9RADAR] anchor=%.2f %.2f yoff=%.2f\n",(double)cx,(double)cy,(double)g_radar_yoff);
#endif
    }
    WITH_OFFSET(fo_641990, off);g_radar_yoff=previous;
}

void f_60cf40(Ctx* c) {  /* fe_distance_race::Draw: the whole animated widget at the right-hand boundary */
    Hud h;
    if (!HUD_BB(h)) { fo_60cf40(c); return; }
    WITH_OFFSET(fo_60cf40, h.off);
}

void f_615b90(Ctx* c) {  /* DrawTimer(this = widget), thiscall */
    uint32_t w = c->ecx;
    Hud h;
    if (!w || !HUD_BB(h) || !LD32(w + 0x04)) { fo_615b90(c); return; }
    uint32_t anim = LD32(w + 0x20);
    if (!LD8(w + 0x2A) && !(anim && LD8(anim + 0x2D))) { fo_615b90(c); return; }
    float x = LDF32(w + 0x2C);  /* the timer's configured horizontal anchor */
    WITH_OFFSET(fo_615b90, edge_offset(&h, x, x));
}

void f_628350(Ctx* c) {  /* DrawPursuit(this = widget), thiscall */
    uint32_t w = c->ecx;
    Hud h;
    /* inactive indicators keep stale quad pointers: the native guards first */
    if (!w || !HUD_BB(h) || !LD8(w)) { fo_628350(c); return; }
    uint32_t panel = LD32(w + 0x08);
    if (!panel) { fo_628350(c); return; }
    WITH_OFFSET(fo_628350, panel_edge_offset(&h, panel));
}

void f_60e260(Ctx* c) {  /* DrawChallenge(this = widget), thiscall */
    uint32_t w = c->ecx;
    Hud h;
    if (!w || !HUD_BB(h) || !LD32(w + 0x04) || !LD8(w + 0x4C) || !(LDF32(w + 0x48) <= 0.0f)) { fo_60e260(c); return; }
    float left = INFINITY, right = -INFINITY;
    for (uint32_t i = 2; i < 18; i++) {  /* the track-and-field gauge builds its quads one by one */
        uint32_t quad = LD32(w + 4 * i);
        if (!quad) continue;
        float x = LDF32(quad + 0x14);
        left = fminf(left, x), right = fmaxf(right, x);
    }
    WITH_OFFSET(fo_60e260, edge_offset(&h, left, right));
}

/* Original pause/zoom map is drawn by 634360 only when its owner +5c4
   is active. The nested +5cc object draws its PanelFile at return 632373.
   Confirm constructor-owned interface frames and active owner, never fog,
   a generic 3D draw or the unrelated corner minimap. */
static _Atomic uint64_t r11_map_seen;
bool usm_native_map_active(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&r11_map_seen);
 return t&&n>=t&&n-t<350000000ull;
}
static bool r11_native_map_draw(Ctx*c){
 if(!title_mem(c->esp,4)||LD32(c->esp)!=0x632373u)return false;
 uint32_t a=c->ebp,p=c->ecx;
 if(a<0x5ccu||!title_mem(a,0x24)||!title_mem(a-0x5ccu,0x5ccu)||LD32(a)!=a-0x5ccu||!LD8(a-8u)||LD32(a+0xc)!=p)return false;
 if(!title_mem(p,0x20)||!title_mem(LD32(p+8),4))return false;
 unsigned n=LD32(p+4);uint32_t list=LD32(p+8);if(n<2||n>256||!title_mem(list,4*n))return false;
 uint32_t first=LD32(a+0x18),second=LD32(a+0x1c);
 if(!title_panel_name(first,"zm_interface_frame")||!title_panel_name(second,"zm_interface_frame2"))return false;
 unsigned matches=0;for(unsigned i=0;i<n;i++){uint32_t q=LD32(list+4*i);if(q==first)matches|=1;if(q==second)matches|=2;}
 if(matches!=3)return false;
 atomic_store(&r11_map_seen,usm_now_ns());
 usm_pad_tutorial_forget();usm_touch_mark_direct_menu();
#ifdef USM_HOST
 static unsigned traced;if(traced++<8)vlog("[R11MAP] native verified owner=%08x panel=%08x context=%d\n",a-0x5ccu,p,usm_pad_context_mode());
#endif
 return true;
}
void f_616a60(Ctx* c) {  /* DrawEdgePanel(this = panel), thiscall: the score, chase distance, tutorial gauge and combo words */
    uint32_t ra = LD32(c->esp), panel = c->ecx;
    r11_native_map_draw(c);
    Hud h;
    if ((ra != 0x6359c1u && ra != 0x635a3cu && ra != 0x63594bu && ra != 0x635a5cu) || !HUD_BB(h)) { fo_616a60(c); return; }
    WITH_OFFSET(fo_616a60, panel_edge_offset(&h, panel));
}


#include <stdlib.h>
#include <stdbool.h>
#include "android_heap.h"
/* The allocator maps a contiguous RW arena. Validate both endpoints, guest overflow,
   and host uintptr overflow before touching any optional diagnostic byte. */
static bool menu_trace_range(uint32_t a,size_t n) {
    if(!rc_guest||!a||!n||a>=0x80000000u||n>(size_t)(0x80000000u-a))return false;
    uintptr_t base=(uintptr_t)rc_guest;
    if(base>UINTPTR_MAX-a||base+a>UINTPTR_MAX-(n-1))return false;
    return usm_heap_contains((const void*)(base+a))&&usm_heap_contains((const void*)(base+a+n-1));
}
static int menu_trace_on(void){
    static int enabled=-1;
    if(enabled<0){
#ifdef USM_MENU_TRACE
        enabled=1;
#else
        const char *s=getenv("USM_MENU_TRACE");enabled=s&&s[0]=='1'&&!s[1];
#endif
    }
    return enabled;
}
static uint64_t menu_trace_mix(uint64_t h,uint32_t v){return (h^v)*1099511628211ull;}
static bool menu_trace_new(uint64_t *seen,unsigned *used,unsigned cap,uint64_t h){
    for(unsigned i=0;i<*used;i++)if(seen[i]==h)return false;
    if(*used>=cap)return false;
    seen[(*used)++]=h;return true;
}
typedef struct {uint32_t w,vt,id,active,slot;int32_t l,t,r,b;} MenuTraceWidget;
static bool menu_trace_widget(uint32_t mgr,uint32_t w,MenuTraceWidget*v){
    if(!v||!menu_trace_range(w,0x30)||LD32(w+0x1c)!=mgr)return false;
    uint32_t vt=LD32(w);if(!menu_trace_range(vt,0x5c))return false;
    *v=(MenuTraceWidget){w,vt,LD32(w+0x2c),LD8(w+0x24),0,
        (int32_t)LD32(w+4),(int32_t)LD32(w+8),(int32_t)LD32(w+12),(int32_t)LD32(w+16)};
    return true;
}
static void menu_trace_inventory(uint32_t mgr,uint32_t ra){
    static uint64_t seen[16];static unsigned used;
    if(!menu_trace_on()||used>=16||!menu_trace_range(mgr,0x34))return;
    uint32_t list=LD32(mgr+0x14),n=LD32(mgr+0x1c);
    float sx=LDF32(mgr+0x2c),sy=LDF32(mgr+0x30);
    if(!n||n>256||!menu_trace_range(list,(size_t)n*4)||!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>32||sy>32)return;
    MenuTraceWidget rows[32];unsigned valid=0,invalid=0;
    uint64_t h=menu_trace_mix(1469598103934665603ull,mgr);h=menu_trace_mix(h,n);
    for(unsigned i=0;i<n;i++){
        MenuTraceWidget v;
        if(!menu_trace_widget(mgr,LD32(list+i*4),&v)){invalid++;continue;}
        h=menu_trace_mix(h,v.id);h=menu_trace_mix(h,v.vt);h=menu_trace_mix(h,v.active!=0);
        v.slot=i;if(valid<32)rows[valid++]=v;
    }
    if(!valid||!menu_trace_new(seen,&used,16,h))return;
    vlog("[MENUTRACE] inventory seq=%u mgr=%08x ra=%08x count=%u logged=%u invalid=%u scale=%.4f,%.4f\n",used,mgr,ra,n,valid,invalid,(double)sx,(double)sy);
    for(unsigned i=0;i<valid;i++){
        MenuTraceWidget v=rows[i];
        vlog("[MENUTRACE] widget seq=%u slot=%u id=%08x class=%08x active=%u box=%d,%d,%d,%d\n",used,v.slot,v.id,v.vt,v.active,v.l,v.t,v.r,v.b);
    }
}
static void menu_trace_rect(Ctx*c,uint32_t kind){
    static uint64_t seen[128];static unsigned used;
    if(!menu_trace_on()||used>=128||!menu_trace_range(c->esp,kind?24:20)||!menu_trace_range(c->ecx,0x30))return;
    uint32_t w=c->ecx,mgr=LD32(w+0x1c);MenuTraceWidget v;
    if(!menu_trace_range(mgr,0x34)||!menu_trace_widget(mgr,w,&v))return;
    uint32_t sp=c->esp,ra=LD32(sp),q[4]={LD32(sp+4),LD32(sp+8),LD32(sp+12),LD32(sp+16)};
    uint64_t h=menu_trace_mix(1469598103934665603ull,kind);h=menu_trace_mix(h,mgr);h=menu_trace_mix(h,v.id);h=menu_trace_mix(h,v.vt);h=menu_trace_mix(h,ra);
    for(unsigned i=0;i<4;i++)h=menu_trace_mix(h,q[i]);
    if(!menu_trace_new(seen,&used,128,h))return;
    vlog("[MENUTRACE] rect kind=%u mgr=%08x id=%08x class=%08x ra=%08x logical=%d,%d,%d,%d old=%d,%d,%d,%d style=%u\n",kind,mgr,v.id,v.vt,ra,(int32_t)q[0],(int32_t)q[1],(int32_t)q[2],(int32_t)q[3],v.l,v.t,v.r,v.b,kind?LD32(sp+20):0);
}
static void menu_trace_text(Ctx*c){
    static uint64_t seen[128];static unsigned used;
    if(!menu_trace_on()||!menu_trace_range(c->esp,44)||!menu_trace_range(c->ecx,0x34))return;
    uint32_t sp=c->esp,mgr=c->ecx,ra=LD32(sp),p=LD32(sp+4);
    menu_trace_inventory(mgr,ra);
    if(used>=128||!p)return;
    uint32_t q[4]={LD32(sp+8),LD32(sp+12),LD32(sp+16),LD32(sp+20)};
    /* Text is char bytes, verified by guest at 5b2535. No raw text or user-entered names in trace. */
    unsigned len=0;uint64_t th=1469598103934665603ull;
    for(;len<96;len++){if(p>UINT32_MAX-len||!menu_trace_range(p+len,1))return;uint8_t b=LD8(p+len);if(!b)break;th=menu_trace_mix(th,b);}
    uint32_t align=LD32(sp+28);float sx=LDF32(sp+32),sy=LDF32(sp+36);
    if(!isfinite(sx)||!isfinite(sy))return;
    uint64_t h=menu_trace_mix(th,mgr);h=menu_trace_mix(h,ra);h=menu_trace_mix(h,align);
    for(unsigned i=0;i<4;i++)h=menu_trace_mix(h,q[i]);
    if(!menu_trace_new(seen,&used,128,h))return;
    vlog("[MENUTRACE] text mgr=%08x ra=%08x fingerprint=%016llx n=%u box=%d,%d,%d,%d align=%u fontScale=%.4f,%.4f\n",mgr,ra,(unsigned long long)th,len,(int32_t)q[0],(int32_t)q[1],(int32_t)q[2],(int32_t)q[3],align,(double)sx,(double)sy);
}

/* ---- menus: widgets keep pixel bounds for drawing and mouse hit tests; PC menus draw pretransformed vertices ---- */
static void set_rect(const Hud* h, uint32_t w, uint32_t first, int x, int y, int width, int height) {
    uint32_t mgr = LD32(w + 28);  /* widget[7] */
    float sx = LDF32(mgr + 44), sy = LDF32(mgr + 48);  /* manager[11], manager[12]: canvas to pixels */
    ST32(w + 4 * first, (uint32_t)(int32_t)(HudX(h, (float)x) * sx));
    ST32(w + 4 * (first + 1), (uint32_t)(int32_t)(HudY(h, (float)y) * sy));
    ST32(w + 4 * (first + 2), (uint32_t)(int32_t)(HudX(h, (float)(x + width - 1)) * sx));
    ST32(w + 4 * (first + 3), (uint32_t)(int32_t)(HudY(h, (float)(y + height - 1)) * sy));
}


static bool pcopt_active(uint32_t m){
 return title_mem(0x965c21u,1)&&LD8(0x965c21u)&&title_mem(0x965de0u,4)
 &&m&&LD32(0x965de0u)==m&&title_mem(m,0x34)&&LD32(m)==0x88ebacu;
}
static bool pcopt_live(void){return title_mem(0x965de0u,4)&&pcopt_active(LD32(0x965de0u));}
static _Atomic uint64_t pcopt_menu_seen;
bool usm_pc_options_visual_active(void){
 uint64_t t=atomic_load(&pcopt_menu_seen),now=usm_now_ns();return t&&now>=t&&now-t<350000000ull;
}
bool usm_pc_options_manager_active(void){return pcopt_live();}
/* Original manager cursor draw, not the native mouse event or selection logic.
 * f585ad0 -> f583000 (manager+0x18 cursor object) -> DrawPrimitive 5830ce.
 * Verify actual resource identities set by the same original draw path.
 * Native COM shim arguments do not include guest return address (rc_call does
 * not push it for rc_native), so match both resource IDs + parent ownership. */
bool usm_pc_options_cursor_draw(uint32_t texture,uint32_t vertex){
 if(!pcopt_live()||!texture||!vertex)return false;
 uint32_t m=LD32(0x965de0u),cursor=LD32(m+0x18);
 return title_mem(cursor,0x20)&&LD32(cursor+0x1c)==m&&LD32(cursor+0x14)==texture&&LD32(cursor+0x18)==vertex;
}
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
 vlog("[MOBILE MENU] native Back handler dispatched: active=%d mode=%u result=%x modal=%u\n",pcopt_live(),LD32(0x9659a8u),LD32(0x922988u),(unsigned)LD8(0x965dfdu));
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

typedef struct {int x,y,w,h;} PCOptRect;
static bool pcopt_rect(Ctx*c,uint32_t w,PCOptRect*r){
 if(!title_mem(w,0x54)||!title_mem(c->esp,20)||!pcopt_active(LD32(w+0x1c)))return false;
 uint32_t ra=LD32(c->esp),parent=c->esi,id=LD32(w+0x2c);
 int x=0,y=0,ww=0,hh=0;
 switch(ra){
 case 0x5a702f:x=0;y=0;ww=640;hh=480;break;
 case 0x5a7078:x=0;y=0;ww=640;hh=113;break;
 case 0x5a70c5:x=32;y=113;ww=576;hh=365;break;
 case 0x5a7115:x=38;y=119;ww=564;hh=353;break;
 case 0x5a7162:{float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f;
    hh=102;ww=(int)lroundf(hh*(199.f/173.f)/d);if(ww>128)ww=128;x=87-ww/2;y=6;break;}
 case 0x5a71ac:x=150;y=46;ww=456;hh=66;break;
 case 0x5a724b:x=150;y=46;ww=152;hh=66;break;
 case 0x5a73a1:x=302;y=46;ww=152;hh=66;break;
 case 0x5a74de:x=454;y=46;ww=152;hh=66;break;
 case 0x5a75ca:x=42;y=418;ww=556;hh=52;break;
 case 0x5a7647:x=324;y=418;ww=272;hh=52;break;
 case 0x5a76fa:x=48;y=126;ww=544;hh=78;break;
 case 0x5a786e:x=388;y=133;ww=172;hh=64;break;
 case 0x5a78cf:x=362;y=147;ww=24;hh=40;break;
 case 0x5a7996:x=569;y=147;ww=24;hh=40;break;
 case 0x5a7a86:x=48;y=212;ww=544;hh=78;break;
 case 0x5a7be8:x=388;y=219;ww=172;hh=64;break;
 case 0x5a7c49:x=362;y=233;ww=24;hh=40;break;
 case 0x5a7d10:x=569;y=233;ww=24;hh=40;break;
 case 0x5a80fd:x=48;y=124;ww=544;hh=62;break;
 case 0x5a82a8:x=388;y=124;ww=172;hh=62;break;
 case 0x5a8311:x=362;y=138;ww=24;hh=40;break;
 case 0x5a83a0:x=569;y=138;ww=24;hh=40;break;
 case 0x5a8b15:x=48;y=190;ww=544;hh=64;break;
 case 0x5a8c06:x=388;y=190;ww=172;hh=64;break;
 case 0x5a8c6a:x=362;y=204;ww=24;hh=40;break;
 case 0x5a8cf5:x=569;y=204;ww=24;hh=40;break;
 case 0x5a86f2:x=388;y=305;ww=172;hh=48;break;
 case 0x5a877b:x=337;y=315;ww=48;hh=36;break;
 case 0x5a8831:x=563;y=315;ww=32;hh=36;break;
 case 0x5a8fa2:x=48;y=418;ww=270;hh=52;break;
 case 0x5a913f:x=48;y=125;ww=505;hh=282;break;
 case 0x5a9346:x=553;y=125;ww=44;hh=282;break;
 case 0x5a9428:x=48;y=418;ww=270;hh=52;break;
 case 0x583a30:
 case 0x583a47:
  if(ra==0x583a47){if(!title_mem(parent,0x9c)||LD32(parent)!=0x88f1e8u||LD32(parent+0x98)!=w||LD32(parent+0x1c)!=LD32(w+0x1c))return false;id=LD32(parent+0x2c);}
  else if(LD32(w)!=0x88f1e8u)return false;
  x=48;ww=544;
  switch(id){case 0x12:y=298;hh=78;break;case 0x19:y=190;hh=62;break;case 0x1a:y=256;hh=100;break;case 0x1c:y=360;hh=52;break;case 0x1d:y=124;hh=62;break;case 0x14:y=258;hh=62;break;case 0x15:y=324;hh=62;break;default:return false;}
  if(ra==0x583a47){x=579;y+=(hh>80?11:(hh-36)/2);ww=hh=0;}
  break;
 default:return false;
 }
 *r=(PCOptRect){x,y,ww,hh};return true;
}
static void pcopt_set(uint32_t w,const PCOptRect*r){
 uint32_t m=LD32(w+0x1c);float sx=LDF32(m+44),sy=LDF32(m+48);
 if(!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>32||sy>32)return;
 ST32(w+4,(uint32_t)(int32_t)lroundf(r->x*sx));
 ST32(w+8,(uint32_t)(int32_t)lroundf(r->y*sy));
 ST32(w+12,(uint32_t)(int32_t)lroundf((r->x+r->w-1)*sx));
 ST32(w+16,(uint32_t)(int32_t)lroundf((r->y+r->h-1)*sy));
}
static void pcopt_text(Ctx*c,uint32_t mgr){
 if(!pcopt_active(mgr)||!title_mem(c->esp,40)||!title_mem(c->esi,0x54)||LD32(c->esi+0x1c)!=mgr)return;
 usm_pad_tutorial_forget();usm_touch_mark_direct_menu();atomic_store(&pcopt_menu_seen,usm_now_ns());
 uint32_t sp=c->esp,ra=LD32(sp),id=LD32(c->esi+0x2c);
 if(ra!=0x5838cdu&&ra!=0x583640u)return;
 /* Preserve original text and center rows vertically, except two-line video row. */
 if(ra==0x5838cdu){
  float sy=LDF32(mgr+48);int32_t t=(int32_t)LD32(sp+12),b=(int32_t)LD32(sp+20);
  if(isfinite(sy)&&sy>0&&sy<32&&b>t){int dy=id==0x1a?(int)lroundf(10*sy):(int)fmaxf(0,(b-t-42*sy)*.5f);ST32(sp+12,(uint32_t)(t+dy));}
 }
 float scale=(id==7||id==8||id==9)?1.65f:(id==0x14||id==0x15||id==0x1a)?1.45f:1.55f;
 uint32_t text=LD32(sp+4);unsigned len=0;
 for(;len<96&&title_mem(text+len,1)&&LD8(text+len);len++){}
 if(len>30)scale*=fmaxf(.8f,30.f/(float)len);
 for(unsigned i=32;i<=36;i+=4){float s=LDF32(sp+i);if(isfinite(s)&&s>0&&s<=2.f)STF32(sp+i,s*scale);}
}

void f_582e40(Ctx* c) {
    menu_trace_rect(c,0);
      /* SetRect(this = widget, x, y, width, height), thiscall; sliders reach it through the same vtable slot */
    uint32_t w = c->ecx, sp = c->esp;
    Hud h;
    if (!w || !hud_get(&h)) { fo_582e40(c); return; }
    int x = (int)LD32(sp + 4), y = (int)LD32(sp + 8), width = (int)LD32(sp + 12), height = (int)LD32(sp + 16);
    PCOptRect mobile;bool mobileRect=pcopt_rect(c,w,&mobile);
    if (LD32(w) == SLIDER_VTABLE) {
        /* sliders draw pretransformed vertices, bypassing the UI matrix: store fitted bounds, then the slider's own update */
        if(mobileRect)pcopt_set(w,&mobile);else set_rect(&h, w, 1, x, y, width, height);
        c->ecx = w;
        rc_call(c, 0x583d20u, 0x582e45u);
        ret_pop(c, c->eax, 4);
        return;
    }
    /* a borrowed texture (the back-buffer snapshot behind a modal dialog) already holds the fitted UI */
    if (!mobileRect&&!LD8(w + 0x50)) { fo_582e40(c); return; }
    if(mobileRect)pcopt_set(w,&mobile);else set_rect(&h, w, 1, x, y, width, height);
    c->ecx = w;
    rc_call(c, LD32(LD32(w) + 4), 0x582e45u);  /* the widget's own update (vtable slot 1) */
    ret_pop(c, c->eax, 4);
}

void f_584fa0(Ctx* c) {
    menu_trace_rect(c,1);
      /* SetHighlightRect(this = widget, x, y, width, height, style), thiscall: the selection artwork's own box */
    uint32_t w = c->ecx, sp = c->esp;
    Hud h;
    if (!w || !hud_get(&h)) { fo_584fa0(c); return; }
    uint32_t style = LD32(sp + 20);
    set_rect(&h, w, 34, (int)LD32(sp + 4), (int)LD32(sp + 8), (int)LD32(sp + 12), (int)LD32(sp + 16));
    ST32(w + 4 * 38, style);
    ret_pop(c, style, 5);
}

void f_5b24f0(Ctx* c) {
    menu_trace_text(c);
      /* DrawMenuText(this = manager, text, left, top, right, bottom, color, alignment, scaleX, scaleY, offset), thiscall */
    uint32_t mgr = c->ecx, sp = c->esp;
    Hud h;
    if (!mgr || !hud_get(&h)) { fo_5b24f0(c); return; }
    pcopt_text(c,mgr);
    float sx = LDF32(mgr + 44), sy = LDF32(mgr + 48);
    if (!(sx > 0.0f) || !(sy > 0.0f)) { fo_5b24f0(c); return; }
    /* the text layout converts pixel bounds to canvas units and the UI matrix fits them again: undo the fit before alignment */
    static const uint32_t slot[4] = {8, 12, 16, 20};  /* left, top, right, bottom (arg 2..5) */
    for (int i = 0; i < 4; i++) {
        float v = (float)(int32_t)LD32(sp + slot[i]);
        float r = (i & 1) ? UnY(&h, v / sy) * sy : UnX(&h, v / sx) * sx;
        ST32(sp + slot[i], (uint32_t)(int32_t)lroundf(r));
    }
    fo_5b24f0(c);
}

#include <time.h>
static unsigned menu_draw_trace_active,menu_draw_trace_hits,menu_draw_trace_title;
static bool menu_draw_trace_ready(void){
    if(!menu_trace_on())return false;
    static uint64_t start;static unsigned delay=20;
    struct timespec ts;if(clock_gettime(CLOCK_MONOTONIC,&ts))return menu_draw_trace_active!=0;
    uint64_t now=(uint64_t)ts.tv_sec*1000000000ull+(uint64_t)ts.tv_nsec;
    if(!start){start=now;const char*s=getenv("USM_MENU_TRACE_START");if(s){unsigned d=(unsigned)strtoul(s,NULL,10);if(d<=120)delay=d;}}
    if(!menu_draw_trace_active&&now>=start+(uint64_t)delay*1000000000ull){menu_draw_trace_active=1;vlog("[MENUDRAW] elapsed activation delay=%u\n",delay);}
    return menu_draw_trace_active!=0;
}
static void menu_trace_frontend(Ctx*c){
    if(!menu_trace_on()||!menu_trace_range(c->esp,4))return;
    uint32_t ra=LD32(c->esp);
    static unsigned calls;if(calls++<8)vlog("[MENUDRAW] cursor hook ra=%08x\n",ra);
    if(ra==0x6191f3u||ra==0x60c107u){
        if(!menu_draw_trace_active)vlog("[MENUDRAW] frontend cursor call ra=%08x\n",ra);
        menu_draw_trace_active=1;menu_draw_trace_hits++;
    }
}
static void menu_trace_quad(Ctx*c){
    static uint64_t seen[256];static unsigned used;
    if(!menu_draw_trace_ready()||!menu_draw_trace_title||menu_draw_trace_hits>menu_draw_trace_title+2||used>=256||!menu_trace_range(c->esp,8))return;
    uint32_t q=LD32(c->esp+4),ra=LD32(c->esp);if(!menu_trace_range(q,0x64))return;
    float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
    for(unsigned i=0;i<4;i++){float x=LDF32(q+i*20),y=LDF32(q+i*20+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192)return;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
    uint32_t tex=LD32(q+0x60),blend=LD32(q+0x58);
    uint64_t h=menu_trace_mix(1469598103934665603ull,ra);h=menu_trace_mix(h,tex);
    float v[4]={l,t,r,b};for(unsigned i=0;i<4;i++)h=menu_trace_mix(h,(uint32_t)(int32_t)lroundf(v[i]/8.f));
    if(!menu_trace_new(seen,&used,256,h))return;
    char panel_name[65]={0};uint32_t panel=c->esi,caller=0;
    if(ra==0x6160ccu&&menu_trace_range(panel,0x48)&&menu_trace_range(c->esp,20)){
        caller=LD32(c->esp+16);uint32_t np=LD32(panel+0x44);
        for(unsigned j=0;j<64&&np&&np<=UINT32_MAX-j&&menu_trace_range(np+j,1);j++){
            uint8_t ch=LD8(np+j);if(!ch)break;if(ch<32||ch>126){panel_name[0]=0;break;}panel_name[j]=(char)ch;
        }
    }
    vlog("[MENUDRAW] quad n=%u framehint=%u ra=%08x tex=%08x blend=%u box=%.1f,%.1f,%.1f,%.1f z=%.5f panel=%08x caller=%08x name=%s verts=%.1f,%.1f:%.1f,%.1f:%.1f,%.1f:%.1f,%.1f\n",used,menu_draw_trace_hits,ra,tex,blend,(double)l,(double)t,(double)r,(double)b,(double)LDF32(q+0x50),panel,caller,panel_name,(double)LDF32(q),(double)LDF32(q+4),(double)LDF32(q+20),(double)LDF32(q+24),(double)LDF32(q+40),(double)LDF32(q+44),(double)LDF32(q+60),(double)LDF32(q+64));
}
static void menu_trace_ngl_text(Ctx*c){
    static uint64_t seen[192];static unsigned used;
    if(!menu_draw_trace_ready()||used>=192||!menu_trace_range(c->esp,36))return;
    uint32_t sp=c->esp,p=LD32(sp+8),ra=LD32(sp),font=LD32(sp+4);if(!p)return;
    unsigned len=0;uint64_t th=1469598103934665603ull;
    for(;len<96;len++){if(p>UINT32_MAX-len||!menu_trace_range(p+len,1))return;uint8_t v=LD8(p+len);if(!v)break;th=menu_trace_mix(th,v);}
    float x=LDF32(sp+12),y=LDF32(sp+16),z=LDF32(sp+20),sx=LDF32(sp+28),sy=LDF32(sp+32);
    if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192||!isfinite(sx)||!isfinite(sy))return;
    if(!menu_draw_trace_title&&ra==0x61774au&&th==0xa1c7698ae138497aull&&fabsf(x-180.f)<3.f&&fabsf(y-237.67f)<3.f&&fabsf(z-901.25f)<.01f){menu_draw_trace_title=menu_draw_trace_hits;vlog("[MENUDRAW] stable title capture begins framehint=%u\n",menu_draw_trace_title);}
    uint64_t h=menu_trace_mix(th,ra);h=menu_trace_mix(h,(uint32_t)(int32_t)lroundf(x/8.f));h=menu_trace_mix(h,(uint32_t)(int32_t)lroundf(y/8.f));
    if(!menu_trace_new(seen,&used,192,h))return;
    uint32_t obj=0,vt=0,caller=0;
    if(ra==0x61774au&&menu_trace_range(c->esi,0x68)&&menu_trace_range(sp,72)){obj=c->esi;vt=LD32(obj);caller=LD32(sp+68);}
    vlog("[MENUDRAW] string framehint=%u ra=%08x font=%08x fingerprint=%016llx n=%u xy=%.2f,%.2f z=%.5f scale=%.4f,%.4f obj=%08x vt=%08x caller=%08x\n",menu_draw_trace_hits,ra,font,(unsigned long long)th,len,(double)x,(double)y,(double)z,(double)sx,(double)sy,obj,vt,caller);
}
static void menu_trace_mesh(Ctx*c){
    static uint64_t seen[64];static unsigned used;
    if(!menu_draw_trace_ready()||!menu_draw_trace_title||menu_draw_trace_hits>menu_draw_trace_title+2||used>=64||!menu_trace_range(c->esp,20))return;
    uint32_t sp=c->esp,ra=LD32(sp),mesh=LD32(sp+4),m=LD32(sp+8);
    if(ra!=0x615f9eu||!menu_trace_range(mesh,4)||!menu_trace_range(m,64))return;
    uint32_t name=LD32(mesh),id=menu_trace_range(name,4)?LD32(name):0;float x=LDF32(m+48),y=LDF32(m+52),z=LDF32(m+56);
    if(!isfinite(x)||!isfinite(y)||!isfinite(z)||fabsf(x)>8192||fabsf(y)>8192)return;
    uint64_t h=menu_trace_mix(1469598103934665603ull,mesh);h=menu_trace_mix(h,LD32(m+48));h=menu_trace_mix(h,LD32(m+52));
    if(!menu_trace_new(seen,&used,64,h))return;
    vlog("[MENUDRAW] mesh framehint=%u ra=%08x mesh=%08x id=%08x pos=%.2f,%.2f,%.2f diag=%.4f,%.4f,%.4f eax=%08x\n",menu_draw_trace_hits,ra,mesh,id,(double)x,(double)y,(double)z,(double)LDF32(m),(double)LDF32(m+20),(double)LDF32(m+40),c->eax);
}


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
static void load_remember(uint32_t a){load_actor=a;load_seen=usm_now_ns();usm_pad_tutorial_forget();usm_touch_mark_direct_menu();}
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
 float f=frontend_fit(sp,row<0?1.18f:(row%2?1.50f:1.75f),245.f),cy=row<0?25.f:load_row_center((unsigned)row/2)+(row%2?24.f:-24.f);
 STF32(sp+12,title_unx(row<0?320.f:329.f));
 STF32(sp+16,title_uny(cy+(y-rawy)*f));STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool marked;if(!marked){marked=true;vlog("[LOAD] original 3 save-slot pairs reflowed (no names logged)\n");}
 return true;
}


#include "touch_context.h"
#include "panel_scope.h"
static uint32_t tutorial_actor;
static bool panel_sense_header;
static uint64_t tutorial_seen;
static _Atomic uint64_t tutorial_public_seen;
static bool tutorial_valid(uint32_t a){
 if(!title_mem(a,0x10a)||LD32(a)!=0x893e78u||LD8(a+0x99)||LD8(a+0xa0))return false;
 unsigned type=LD32(a+0x9c),offset=type==1?0x48:type==2?0x3c:type==3?0x40:type==4?0x44:0x4c;
 uint32_t ok=LD32(a+0x8c),panel=LD32(a+offset);
 const char*gradient=type==1?"tb_big_gradient_hints":type==2?"tb_big_gradient_m_completed":type==3?"tb_big_gradient_m_failed":type==4?"tb_big_gradient_reward":type==0?"tb_big_gradient_generic_text":NULL;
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
 if(new_popup)panel_sense_header=false;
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
 if(ra==0x60d759u){
  tutorial_mark(a);
#ifdef USM_HOST
  static unsigned generic;if(LD32(a+0x9c)==0&&generic++<8)vlog("[R11MODAL] actual generic text modal, native touch active\n");
#endif
 }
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
 if(header&&LD32(a+0x9c)==1u&&title_mem(sp,12)){
    uint32_t p=LD32(sp+8),h=2166136261u;unsigned n=0;bool end=false;
    for(;n<64;n++){if(p>UINT32_MAX-n||!title_mem(p+n,1))break;uint8_t v=LD8(p+n);if(!v){end=true;break;}h=(h^v)*16777619u;}
    panel_sense_header=end&&panel_sense_header_hash(n,h);
 }

 if(body&&LD32(tutorial_actor+0x9c)==1u&&title_mem(sp,12)){
    uint32_t p=LD32(sp+8);char bodytext[1024];size_t n=0;bool complete=false;
    for(;n<sizeof bodytext-1;n++){
        if(p>UINT32_MAX-n||!title_mem(p+(uint32_t)n,1))break;
        bodytext[n]=(char)LD8(p+(uint32_t)n);if(!bodytext[n]){complete=true;break;}
    }
    if(complete){
        extern uint32_t usm_prompt_rendered_actions(uint32_t);
        uint32_t mask=usm_prompt_rendered_actions(p);if(!mask)mask=usm_touch_tutorial_quoted_mask(bodytext);
        usm_pad_note_tutorial_body(mask,usm_now_ns());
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

static bool profile_quad_reflow(Ctx*c,uint32_t q);

/* Original FE font descriptors: seven int32 glyph values, including width and
   advance; use actual supplied string only to fit it, never log/copy its content. */
static float frontend_run_width(uint32_t sp){
 if(!title_mem(sp,36))return 0;
 uint32_t f=LD32(sp+4),str=LD32(sp+8);float sx=LDF32(sp+28);
 if(!title_mem(f,0x50)||!title_mem(str,1)||!isfinite(sx)||sx<=0||sx>4)return 0;
 uint32_t first=LD32(f+0x38),count=LD32(f+0x3c),gl=LD32(f+0x28);
 if(!count||count>512||first>255||!title_mem(gl,count*28u))return 0;
 float advance=0,left=0,right=0;unsigned n;
 for(n=0;n<128;n++){
  if(!title_mem(str+n,1))return 0;unsigned ch=LD8(str+n);if(!ch)break;
  if(ch<first||ch-first>=count)return 0;uint32_t g=gl+28*(ch-first);
  int32_t w=(int32_t)LD32(g+8),offset=(int32_t)LD32(g+16),a=(int32_t)LD32(g+24);
  if(w<0||w>256||abs(offset)>128||a<0||a>256)return 0;
  left=fminf(left,advance+offset);right=fmaxf(right,advance+offset+w);advance+=a;
 }
 return n&&n<128?fmaxf(right,advance)*sx-left*sx:0;
}
static bool r11_loading_text_reflow(uint32_t sp){
 Hud h;float hx=hud_get(&h)?h.sx:1.f;
 USMR11Loading r;float sx=LDF32(sp+28),sy=LDF32(sp+32),w=frontend_run_width(sp);
 if(!usm_r11_loading_geometry(w,hx,sx,sy,&r))return false;
 STF32(sp+12,title_unx(r.x));STF32(sp+16,title_uny(r.y));
 STF32(sp+28,sx*r.f);STF32(sp+32,sy*r.f);return true;
}
static float frontend_fit(uint32_t sp,float f,float available){
 Hud h;float hx=hud_get(&h)?h.sx:1.f,w=frontend_run_width(sp);
 return w>0&&hx>.1f?fminf(f,available/(w*hx)):f;
}
static bool frontend_spider_reflow(Ctx*c,uint32_t q){
 /* Exact original title and load art from named-panel trace/constructor. */
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t ra=LD32(c->esp+16),p=c->esi,a=LD32(c->esp+12);
 bool title=ra==0x613a17u&&title_valid(c->ebx),load=ra==0x613c97u&&load_valid(a)&&p==LD32(a+0xb4);
 if((!title&&!load)||!title_panel_name(p,"mm_textbox_spider"))return false;
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 /* Original white artwork now fits the upper header strip instead of being
    stranded beneath the relocated panel. Preserve physical aspect/UVs. */
 float f=.62f,cx=534.f,sourceCx=(l+r)*.5f;
 for(unsigned i=0;i<4;i++){
  float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
  STF32(q+20*i,title_unx(cx+(x-sourceCx)*f*hx));
  STF32(q+20*i,title_uny(2.f+(y-(t+42.f))*f*hy));
 }
 return true;
}


static uint32_t pause_actor;static uint64_t pause_seen;
static bool pause_valid(uint32_t a){
 if(!title_mem(a,0x100)||LD32(a)!=0x893f38u||LD8(a+0xf8)||LD32(a+0xfc)>1u)return false;
 float prev=0;unsigned count=9-LD32(a+0xfc);for(unsigned i=0;i<count;i++){uint32_t p=LD32(a+0x78+4*i);if(!title_mem(p,0x68)||LD32(p)!=0x879fe0u)return false;float x=LDF32(p+0x34),y=LDF32(p+0x38);if(!isfinite(x)||!isfinite(y)||x<540.f||x>640.f||y<130.f||y>420.f||(i&&(y-prev<12.f||y-prev>36.f)))return false;prev=y;}
 return true;
}
static bool pause_recent(void){uint64_t t=usm_now_ns();return pause_seen&&t>=pause_seen&&t-pause_seen<180000000ull&&pause_valid(pause_actor)&&(LD8(pause_actor+0x28)&0x80);}
static unsigned pause_rows(void){return pause_actor&&title_mem(pause_actor,0x100)&&LD32(pause_actor+0xfc)==0?9:8;}
static void pause_cell(unsigned i,float*x,float*y){if(pause_rows()==9){*x=365.f+108.f*(i/3);*y=177.f+85.f*(i%3);}else{*x=397.f+156.f*(i/4);*y=166.f+66.f*(i%4);}}
static void pause_fit_quad(uint32_t q,float l,float t,float r,float b,float nl,float nt,float nr,float nb,float uc,float vc){
 float ul=LDF32(q+8),ur=ul,vt=LDF32(q+12),vb=vt;for(unsigned i=0;i<4;i++){float u=LDF32(q+20*i+8),v=LDF32(q+20*i+12);ul=fminf(ul,u);ur=fmaxf(ur,u);vt=fminf(vt,v);vb=fmaxf(vb,v);}float um=(ul+ur)*.5f,vm=(vt+vb)*.5f;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));if(uc<.999f)STF32(q+20*i+8,um+(LDF32(q+20*i+8)-um)*uc);if(vc<.999f)STF32(q+20*i+12,vm+(LDF32(q+20*i+12)-vm)*vc);}
}
static bool pause_resume_live;
static uint32_t pause_resume_common(void){
 if(!pause_recent()||!title_mem(pause_actor+0xac,4))return 0;
 uint32_t a=LD32(pause_actor+0xac);if(!title_mem(a,0x34))return 0;
 uint32_t common=LD32(a+0x30);return title_mem(common,0x2a)?common:0;
}
static void pause_resume_invalidate(void){
 if(!pause_resume_live)return;
 if(!title_mem(pause_actor,0x100)||LD32(pause_actor)!=0x893f38u||!(LD8(pause_actor+0x28)&0x80)||LD8(pause_actor+0xf8)||
 (title_mem(0x965c21u,1)&&LD8(0x965c21u))){atomic_store(&usm_pause_resume_seen,0);usm_pad_pause_resume_clear();pause_resume_live=false;}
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
 if(inner){pause_resume_live=true;uint64_t t=usm_now_ns();atomic_store(&usm_pause_resume_seen,t);usm_pad_pause_resume_seen(pause_actor,t);}
 return true;
}
static bool pause_quad_reflow(Ctx*c,uint32_t q){uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu)return false;uint32_t a=LD32(sp+12),ra=LD32(sp+16),p=c->esi;if(!pause_valid(a))return false;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y)||fabsf(x)>8192||fabsf(y)>8192)return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}if(r-l<1||b-t<1)return false;
 bool left=false,crest=false,blue=false;float nl=l,nr=r,nt=t,nb=b,uc=1,vc=1;
 if(ra==0x61c3d7u){
  if(p==LD32(a+0x3c)&&title_panel_name(p,"pm_splash_back_01a"))left=true;
  else if(p==LD32(a+0x44)&&title_panel_name(p,"pm_splash_back_02a"))left=true;
  else if(p==LD32(a+0x4c)&&title_panel_name(p,"pm_splash_back_03a"))left=true;
  else if(p==LD32(a+0x54)&&title_panel_name(p,"pm_splash_back_stub_01"))left=true;
  else if(p==LD32(a+0x40)&&title_panel_name(p,"pm_splash_back_01b")){nl=307;nr=640;nt=1;nb=480;}
  else if(p==LD32(a+0x48)&&title_panel_name(p,"pm_splash_back_02b")){nl=315;nr=632;nt=21;nb=460;}
  else if(p==LD32(a+0x50)&&title_panel_name(p,"pm_splash_back_03b")){nl=317;nr=630;nt=23;nb=458;blue=true;}
  else if(p==LD32(a+0x58)&&title_panel_name(p,"pm_splash_back_stub_02")){nl=561;nr=640;nt=1;nb=480;}
  else if(p==LD32(a+0x5c)&&title_panel_name(p,"pm_splash_icon"))crest=true;
  else return false;
 }else if(ra==0x61c416u&&p==LD32(a+0x70)&&title_panel_name(p,"pm_splash_back_04"))left=true;
 else if(ra==0x61c40cu&&p==LD32(a+0x74)&&title_panel_name(p,"pm_splash_back_venom"))left=true;
 else if((ra==0x61c450u&&p==LD32(a+0x60)&&title_panel_name(p,"pm_splash_hilite_text"))||(ra==0x61c458u&&p==LD32(a+0x64)&&title_panel_name(p,"pm_splash_hilite_text_01"))){unsigned i=LD32(a+0xb0);if(i>=9-LD32(a+0xfc))return false;pause_actor=a;float cx,cy;pause_cell(i,&cx,&cy);float dx=pause_rows()==9?(ra==0x61c450u?51:49):(ra==0x61c450u?74:72),dy=pause_rows()==9?(ra==0x61c450u?36:33):(ra==0x61c450u?29:26);nl=cx-dx;nr=cx+dx;nt=cy-dy;nb=cy+dy;}
 else return false;
 if(left){nl=110+(l-125.5f)*.95f*hx;nr=110+(r-125.5f)*.95f*hx;nt=240+(t-240)*.95f*hy;nb=240+(b-240)*.95f*hy;}
 if(crest){nl=275+(l-320.5f)*.85f*hx;nr=275+(r-320.5f)*.85f*hx;nt=105+(t-107.5f)*.85f*hy;nb=105+(b-107.5f)*.85f*hy;}
 if(blue){float f=fmaxf((nr-nl)/((r-l)*hx),(nb-nt)/((b-t)*hy));uc=fminf(1,(nr-nl)/((r-l)*hx*f));vc=fminf(1,(nb-nt)/((b-t)*hy*f));}
 pause_actor=a;pause_seen=usm_now_ns();usm_pad_tutorial_forget();r8_loading_direct_clear();usm_touch_mark_native_menu();atomic_store(&usm_direct_menu_seen,usm_now_ns());
 pause_fit_quad(q,l,t,r,b,nl,nt,nr,nb,uc,vc);return true;
}
static bool pause_text_reflow(Ctx*c,uint32_t sp){if(!pause_recent()||!title_mem(sp,72)||LD32(sp)!=0x61774au||LD32(sp+68)!=0x61c437u)return false;uint32_t p=c->esi;int i=-1;for(unsigned j=0;j<pause_rows();j++)if(p==LD32(pause_actor+0x78+4*j)){i=j;break;}if(i<0)return false;
 float x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32),rawx=LDF32(p+0x34),rawy=LDF32(p+0x38),w=rawx-x;if(!isfinite(w)||w<=0||w>300||!isfinite(y)||!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0)return false;Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}float cx,cy;pause_cell(i,&cx,&cy);float f=fminf(1.85f,(pause_rows()==9?98.f:142.f)/(w*hx));STF32(sp+12,title_unx(cx-w*f*hx*.5f));STF32(sp+16,title_uny(cy+(y-rawy)*f*hy));STF32(sp+28,sx*f);STF32(sp+32,sy*f);return true;
}
bool usm_pause_map_cursor(int32_t*x,int32_t*y){if(!x||!y||!pause_recent())return false;uint32_t g;if(!title_mem(0x96191cu,4)||!title_mem(g=LD32(0x96191cu),0x138))return false;uint32_t w=LD32(g+0x118),h=LD32(g+0x11c);if(w<160||w>8192||h<120||h>8192)return false;float tx=-32,ty=-32;for(unsigned i=0;i<pause_rows();i++){float cx,cy;pause_cell(i,&cx,&cy);if(fabsf(*x-cx)<(pause_rows()==9?53:76)&&fabsf(*y-cy)<(pause_rows()==9?40:33)){uint32_t p=LD32(pause_actor+0x78+4*i);tx=LDF32(p+0x34)-40;ty=LDF32(p+0x38);break;}}
 
 *x=(int32_t)lroundf(tx*w/640.f);*y=(int32_t)lroundf(ty*h/480.f);return true;
}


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
 if(!title_mem(p,0x48)||LD32(p+0x30))return false;
 uint32_t count=LD32(p+0x20),list=LD32(p+0x24);if(!count||count>32||!title_mem(list,4*count))return false;
 unsigned visible=0;float l=INFINITY,r=-INFINITY,t=INFINITY,b=-INFINITY;
 for(unsigned k=0;k<count;k++){
   uint32_t child=LD32(list+4*k);if(!title_mem(child,0x79))return false;
   if(!LD8(child+0x78))continue;
   uint32_t q=child+0x14;visible++;
   for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
     if(!isfinite(x)||!isfinite(y)||fabsf(x)>1000||fabsf(y)>1000)return false;
     l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 }
 if(!visible||r-l<60||r-l>620||b-t<20||b-t>230)return false;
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


#include "qte_visible_catalog.h"
static USMQTEVisibleRun r8_qte_visible_run;
static uint32_t r8_qte_visible_actor;static uint64_t r8_qte_visible_seen;
static unsigned r8_qte_reported;
/* Actual type-1 mini hint PanelQuad render from the real trace, before any
   layout/geometry measurement. The last visible gradient child precedes text. */
static void r8_qte_visible_quad(Ctx*c){
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu||LD32(sp+16)!=0x60d1e7u)return;
 uint32_t a=LD32(sp+12);if(!r8_mini_valid(a)||LD32(a+0xb0)!=1||c->esi!=LD32(a+0xa0))return;
 r8_qte_visible_actor=a;r8_qte_visible_seen=usm_now_ns();usm_pad_visible_prompt_begin(r8_qte_visible_seen);usm_qte_visible_begin(&r8_qte_visible_run);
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
 extern uint32_t usm_prompt_rendered_actions(uint32_t);
 uint32_t mask=usm_prompt_rendered_actions(p);if(!mask)mask=usm_touch_tutorial_quoted_mask(body);
 usm_pad_note_visible_prompt(mask,now); /* exact visible mini body, replace prior carried hint */
 unsigned kind=usm_qte_visible_line(&r8_qte_visible_run,body);
 if(kind){usm_pad_note_gesture_hint(kind,now);if(kind!=r8_qte_reported){r8_qte_reported=kind;vlog("[R8QTE] exact visible mini gesture=%u\n",kind);}}
}

/* Actual mini hint draw, independent of geometry reflow measurement. */
static uint32_t panel_mini_actor,panel_mini_mask;
static uint64_t panel_mini_epoch,panel_punchkick_seen;
static void panel_mini_quad(Ctx*c){
 uint32_t sp=c->esp;if(!title_mem(sp,20)||LD32(sp)!=0x6160ccu||LD32(sp+16)!=0x60d1e7u)return;
 uint32_t a=LD32(sp+12);if(!r8_mini_valid(a)||LD32(a+0xb0)!=1||c->esi!=LD32(a+0xa0))return;
 if(a!=panel_mini_actor)panel_punchkick_seen=0;
 panel_mini_actor=a;panel_mini_epoch=usm_now_ns();panel_mini_mask=0;
}
static void panel_mini_text(Ctx*c,uint32_t sp){
 uint64_t now=usm_now_ns(),t=panel_mini_epoch;uint32_t a=panel_mini_actor;
 if(!t||now<t||now-t>=180000000ull||!r8_mini_valid(a)||LD32(a+0xb0)!=1||!title_mem(sp,0x100)||LD32(sp)!=0x617bd8u)return;
 bool chain=false;for(unsigned i=36;i<0x100;i+=4)if(LD32(sp+i)==0x60d435u){chain=true;break;}if(!chain)return;
 uint32_t p=LD32(sp+8);char body[513];unsigned n=0;bool end=false;
 for(;n<sizeof body-1;n++){if(p>UINT32_MAX-n||!title_mem(p+n,1))break;body[n]=(char)LD8(p+n);if(!body[n]){end=true;break;}}
 if(!end||!n)return;
 extern uint32_t usm_prompt_rendered_actions(uint32_t);
 uint32_t mask=usm_prompt_rendered_actions(p);if(!mask)mask=usm_touch_tutorial_quoted_mask(body);
 panel_mini_mask|=mask;uint32_t pair=(1u<<USM_PUNCH)|(1u<<USM_KICK);
 if(panel_mini_mask&~pair)panel_punchkick_seen=0;
 else if(panel_mini_mask==pair)panel_punchkick_seen=now;
}
bool usm_panel_recent_punchkick(void){uint64_t t=panel_punchkick_seen,n=usm_now_ns();return t&&n>=t&&n-t<=650000000ull;}
void f_77afe0(Ctx*c){
 pause_resume_invalidate();panel_mini_quad(c);
 r8_qte_visible_quad(c);
 if(title_mem(c->esp,20)&&LD32(c->esp)==0x6160ccu){if(title_panel_name(c->esi,"loading_bkg")||r8_pre_main_panel(c->esi,LD32(c->esp+16))||r8_early_background(c->esi,LD32(c->esp+16)))r8_loading_backdrop_mark();else if(title_panel_name(c->esi,"mm_loading_bar_gauge")&&!usm_press_start_active())r8_loading_mark();}
 if(title_mem(c->esp,8)&&LD32(c->esp)==0x594e58u){c->target=LD32(c->esp);c->esp+=4;return;}
 if(title_mem(c->esp,20)&&LD32(c->esp)==0x6160ccu&&LD32(c->esp+16)==0x60e2a5u){
  uint32_t mgr=LD32(0x937b18u),meter=title_mem(mgr,0x18)?LD32(mgr+0x14):0;
  if(title_mem(meter,0x68)&&LD32(meter)==0x893f28u&&LD8(meter+4)&&LD8(meter+0x4c)&&
     LDF32(meter+0x48)<=0&&LD32(meter+0x40)==c->esi&&title_mem(c->esi,0x64)&&title_panel_name(c->esi,"FT_arrow_black"))
   usm_pad_escape_draw(meter,LDF32(meter+0x50));
 }

 uint32_t q=title_mem(c->esp,8)?LD32(c->esp+4):0,save[16];bool changed=false;
 if(title_mem(q,0x64)){for(unsigned i=0;i<4;i++){for(unsigned j=0;j<4;j++)save[i*4+j]=LD32(q+20*i+4*j);}changed=pause_resume_quad(c,q)||r8_mini_quad(c,q)||pause_quad_reflow(c,q)||frontend_spider_reflow(c,q)||profile_quad_reflow(c,q)||title_quad_reflow(c,q)||load_quad_reflow(c,q)||tutorial_quad_reflow(c,q);}
 title_original_77afe0(c);
 if(changed)for(unsigned i=0;i<4;i++){for(unsigned j=0;j<4;j++)ST32(q+20*i+4*j,save[i*4+j]);}
}

#include "profile_keyboard.h"
#include "free_profile_auto.h"
#include <pthread.h>
#include <stdlib.h>
#include <stdatomic.h>
static _Atomic uint64_t profile_seen;
static _Atomic bool profile_ready;
static _Atomic int profile_text_l,profile_text_t,profile_text_r,profile_text_b,profile_ok_x,profile_ok_y;
static uint32_t profile_actor;
static pthread_mutex_t profile_key_lock=PTHREAD_MUTEX_INITIALIZER;
static USMProfileKeys profile_keys;
static _Atomic uint32_t profile_generation;
static _Atomic uint64_t profile_back_seen;
static uint32_t profile_back_pending;
static uint64_t profile_back_requested;
static bool profile_back_busy;
static void profile_clear_locked(void){
 usm_profile_keys_clear(&profile_keys);
 profile_back_pending=0;profile_back_requested=0;profile_back_busy=false;
}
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
void usm_profile_clear_keys(void){pthread_mutex_lock(&profile_key_lock);profile_clear_locked();pthread_mutex_unlock(&profile_key_lock);}
/* Original manager has seven actors. Slot 3 is title (6138f0),
   slot 5 is Create Profile (633200), current profile owner is a+140.
   State1 originally refuses profile-level cancel; use its own controller's
   documented return helper 60c1c0, which orderly deactivates the old actor
   and activates title through 60c1e0. No external writes to game state. */
static unsigned profile_native_back_plan(uint32_t*controller){
 uint32_t a=profile_actor;
 if(!profile_game_context()||!title_mem(a,0x148)||LD32(a)!=0x895790u||
    LD32(0x895790u+0x50u)!=0x6248c0u||LD8(a+0x13a)||LD8(a+0x13b)||LD8(a+0x13c))return 0;
 uint32_t m=LD32(a+0x140);
 if(!title_mem(m,0x38)||LD32(m)!=0x89a270u||LD32(0x89a270u+0xc)!=0x60c1e0u)return 0;
 uint32_t list=LD32(m+4),count=LD32(m+0x14),idx=LD32(m+0xc),st=LD32(m+0x30);
 if(count!=7||idx!=5||!title_mem(list,4*count)||LD32(list+4*idx)!=a)return 0;
 uint32_t title=LD32(list+12);if(!title_valid(title)||LD32(title)!=0x8946f8u)return 0;
 uint32_t p=LD32(list+8);if(!title_mem(p,0x10c))return 0;
 unsigned state=LD32(p+0x108);
#ifdef USM_HOST
 static unsigned logged;if(logged++<6)vlog("[R11BACKPLAN] parent=%08x selected=%u state=%u profile mode=%u title=%08x\n",m,idx,st,state,title);
#endif
 if(controller)*controller=m;
 if(state==2)return 2;
 return state==1&&st>6&&st<=11?1:0;
}
static bool profile_native_can_back(void){return profile_native_back_plan(NULL)!=0;}
bool usm_profile_back_available(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&profile_back_seen);
 return usm_profile_active()&&t&&n>=t&&n-t<180000000ull;
}
bool usm_profile_back_request(void){
 if(!usm_profile_back_available())return false;
 pthread_mutex_lock(&profile_key_lock);
 uint32_t gen=atomic_load(&profile_generation);
 bool ok=gen&&usm_profile_back_available()&&!profile_back_pending&&!profile_back_busy;
 if(ok){usm_profile_keys_clear(&profile_keys);profile_back_pending=gen;profile_back_requested=usm_now_ns();profile_back_busy=true;}
 pthread_mutex_unlock(&profile_key_lock);return ok;
}
/* Like the existing native options Back seam, process only from the actual
   guest message loop. Invoke the original selected profile event method,
   not global right-click injection. Original state/animation is authoritative. */
bool usm_profile_native_back_tick(Ctx*c){
 if(!c)return false;
 pthread_mutex_lock(&profile_key_lock);
 uint32_t gen=atomic_load(&profile_generation);uint64_t now=usm_now_ns();
 bool pending=profile_back_pending!=0;
 uint32_t m=0;unsigned plan=profile_native_back_plan(&m);
 bool ok=pending&&profile_back_pending==gen&&profile_back_requested&&now>=profile_back_requested&&now-profile_back_requested<=1000000000ull&&plan;
 if(pending&&!ok&&(!profile_back_requested||now<profile_back_requested||now-profile_back_requested>1000000000ull||profile_back_pending!=gen)){profile_back_pending=0;profile_back_busy=false;}
 if(ok)profile_back_pending=0;
 pthread_mutex_unlock(&profile_key_lock);
 if(!ok)return false;
 uint32_t a=profile_actor,old_ecx=c->ecx,old_esp=c->esp;
 bool started=false;
 if(plan==1){
  c->ecx=m;guest_call(0x60c1c0u,0,NULL);
  started=title_mem(m,0x38)&&LD32(m+0xc)==3&&LD32(m+0x30)==6;
 }else{
  uint32_t args[3]={0x205u,0,0};
  c->ecx=a;guest_call(0x613e60u,3,args);
  started=title_mem(a,0x148)&&LD8(a+0x13b)!=0;
 }
 c->ecx=old_ecx;c->esp=old_esp;
 if(!started){pthread_mutex_lock(&profile_key_lock);profile_back_busy=false;pthread_mutex_unlock(&profile_key_lock);}
 atomic_store(&profile_back_seen,0);
#ifdef USM_HOST
 vlog("[R11BACK] original back plan=%u accepted=%d\n",plan,started);
#endif
 return true;
}
bool usm_profile_key_peek(USMNativeMsg*out,uint32_t hwnd,uint32_t min,uint32_t max,bool remove){
 pthread_mutex_lock(&profile_key_lock);bool r=false;
 if(profile_game_context())r=usm_profile_keys_peek(&profile_keys,out,hwnd,min,max,remove);
 else profile_clear_locked();
 pthread_mutex_unlock(&profile_key_lock);return r;
}
bool usm_profile_key_dispatch_allowed(uint32_t ascii){return usm_profile_key_valid(ascii)&&profile_game_context();}
static float profile_hudx(float x){Hud h;return hud_get(&h)?HudX(&h,x):x;}
static float profile_hudy(float y){Hud h;return hud_get(&h)?HudY(&h,y):y;}
/* True profile Draw calls OK FEText at 613e3e/613e41. Its caller held the actor in ESI.
   Saved ESI at string hook sp+48, actual FEText object is c->esi. */

static float frontend_run_width(uint32_t sp);
static float profile_letter_x(uint32_t a,unsigned i){
 uint32_t p=LD32(a+0xec);unsigned sel=LD16(a+0x138),lo=8,hi=0;
 if(!title_mem(p,8))return 124.f+56.f*i;
 for(unsigned j=0;j<8;j++){uint8_t v=LD8(p+j);if(v&&v!=0x20){if(lo==8)lo=j;hi=j;}}
 if(lo==8)lo=hi=sel;
 float center=(lo+hi)*.5f;float far=fmaxf(fabsf(sel-center),fmaxf(fabsf(lo-center),fabsf(hi-center)));
 float step=far>0?fminf(56.f,208.f/far):56.f;return 320.f+((float)i-center)*step;
}
static bool profile_recent(void){
 uint64_t n=usm_now_ns(),t=atomic_load(&profile_seen);
 return t&&n>=t&&n-t<180000000ull&&profile_valid(profile_actor)&&(!title_recent()||usm_title_seen<=t);
}
static void profile_mark(uint32_t a){
 uint64_t prior_seen=atomic_load(&profile_seen),mark_now=usm_now_ns();
 if(profile_actor!=a||!prior_seen||mark_now<prior_seen||mark_now-prior_seen>2000000000ull){
  atomic_store(&profile_ready,false);atomic_store(&profile_back_seen,0);usm_profile_clear_keys();uint32_t gen=atomic_load(&profile_generation);atomic_store(&profile_generation,gen==UINT32_MAX?1:gen+1);
 }
 profile_actor=a;
 atomic_store(&profile_text_l,88);atomic_store(&profile_text_r,552);
 atomic_store(&profile_text_t,184);atomic_store(&profile_text_b,310);
 atomic_store(&profile_ok_x,320);atomic_store(&profile_ok_y,374);
 atomic_store(&profile_ready,profile_stable(a));atomic_store(&profile_seen,usm_now_ns());
 atomic_store(&profile_back_seen,profile_native_can_back()?usm_now_ns():0);
 usm_pad_tutorial_forget();usm_touch_mark_direct_menu();
}
static bool profile_quad_reflow(Ctx*c,uint32_t q){
 if(!title_mem(c->esp,20)||LD32(c->esp)!=0x6160ccu||!title_mem(q,0x64))return false;
 uint32_t a=LD32(c->esp+12),p=c->esi,ra=LD32(c->esp+16);
 if(!profile_valid(a)||!title_mem(p,0x48))return false;
 if(ra!=0x613dd9u&&ra!=0x613df7u&&ra!=0x613e0fu&&ra!=0x613e20u)return false;
 float l=LDF32(q),r=l,t=LDF32(q+4),b=t;
 for(unsigned i=0;i<4;i++){float x=LDF32(q+20*i),y=LDF32(q+20*i+4);if(!isfinite(x)||!isfinite(y))return false;l=fminf(l,x);r=fmaxf(r,x);t=fminf(t,y);b=fmaxf(b,y);}
 if(r-l<1||b-t<1)return false;
 float nl=0,nr=0,nt=0,nb=0;
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 if(ra==0x613dd9u&&p==LD32(a+0x2c)&&title_panel_name(p,"mm_logo_medium")){
  float d=isfinite(g_aspect_diff)&&g_aspect_diff>.25f?g_aspect_diff:1.f;
  float hh=128.f,ww=fminf(140.f,hh*(291.f/244.f)/d);
  nl=80-ww*.5f;nr=80+ww*.5f;nt=3;nb=131;
 }else if(ra==0x613e0fu&&p==LD32(a+0x94)&&title_panel_name(p,"mm_textbox_frame")){nl=70;nr=570;nt=125;nb=441;}
 else if(ra==0x613e0fu&&p==LD32(a+0x98)&&title_panel_name(p,"mm_textbox_gradient")){nl=77;nr=563;nt=132;nb=434;}
 else if(ra==0x613e0fu&&p==LD32(a+0x9c)&&title_panel_name(p,"mm_textbox_outline")){nl=75;nr=565;nt=130;nb=436;}
 else if(ra==0x613e0fu&&p==LD32(a+0xa0)&&title_panel_name(p,"mm_textbox_spider")){
  float cx=(l+r)*.5f,f=.92f;nl=405+(l-cx)*f*hx;nr=405+(r-cx)*f*hx;nt=18.f-(42.f*f*hy);nb=nt+(b-t)*f*hy;
 }else if(ra==0x613df7u&&(p==LD32(a+0x8c)||p==LD32(a+0x90))){
  bool inner=title_panel_name(p,"mm_newname_box_hilite_a");
  if(!inner&&!title_panel_name(p,"mm_newname_box_hilite_b"))return false;
  nl=inner?92:88;nr=inner?548:552;nt=inner?206:202;nb=inner?282:286;
 }else if(ra==0x613e20u&&p==LD32(a+0xa4)&&title_panel_name(p,"mm_newname_burst_hilite")){
  unsigned i=LD16(a+0x138);float cx=(l+r)*.5f,cy=(t+b)*.5f;
  float f=fminf(1.05f,92.f/fmaxf(1,(r-l)*hx));
  nl=profile_letter_x(a,i)+(l-cx)*f*hx;nr=profile_letter_x(a,i)+(r-cx)*f*hx;
  nt=244+(t-cy)*f*hy;nb=244+(b-cy)*f*hy;
 }else return false;
 profile_mark(a);
 for(unsigned i=0;i<4;i++){
  float x=LDF32(q+20*i),y=LDF32(q+20*i+4);
  STF32(q+20*i,title_unx(nl+(x-l)*(nr-nl)/(r-l)));
  STF32(q+20*i+4,title_uny(nt+(y-t)*(nb-nt)/(b-t)));
 }
 static bool logged;if(!logged){logged=true;vlog("[PROFILE] original named panels reflowed for native touch\n");}
 return true;
}
static bool profile_text_reflow(Ctx*c,uint32_t sp){
 if(!title_mem(sp,72)||LD32(sp)!=0x61774au||!title_mem(c->esi,0x68)||LD32(c->esi)!=0x879fe0u)return false;
 uint32_t caller=LD32(sp+68),saved=LD32(sp+48),a=0,p=c->esi;int letter=-1,kind=-1;
 /* Original draw uses ESI actor except inside the eight-letter loop, where
    ESI walks the actual actor text-pointer array. */
 if(caller==0x613e57u){
  for(unsigned i=0;i<8;i++){uint32_t off=0xc4+4*i;if(saved<off)continue;uint32_t candidate=saved-off;
   if(profile_valid(candidate)&&LD32(candidate+off)==p){a=candidate;letter=(int)i;kind=2;break;}}
 }else if(profile_valid(saved)){
  a=saved;
  if(caller==0x613e2bu&&LD32(a+0x124)==p)kind=0;
  else if(caller==0x613e41u&&LD32(a+0x144)==p)kind=1;
  else if(caller==0x613e36u&&LD32(a+0xc0)==p){kind=2;letter=LD16(a+0x138);}
 }
 if(kind<0)return false;
 float ox=LDF32(p+0x34),oy=LDF32(p+0x38),x=LDF32(sp+12),y=LDF32(sp+16),sx=LDF32(sp+28),sy=LDF32(sp+32);
 if(!isfinite(ox)||!isfinite(oy)||!isfinite(x)||!isfinite(y)||!isfinite(sx)||!isfinite(sy))return false;
 profile_mark(a);
 Hud h;float hx=1,hy=1;if(hud_get(&h)){hx=h.sx;hy=h.sy;}
 float cx=kind==2?profile_letter_x(a,(unsigned)letter):320.f,cy=kind==0?114.f:kind==1?374.f:244.f;
 float f=frontend_fit(sp,kind==0?1.52f:kind==1?2.15f:1.28f,kind==0?475.f:kind==1?120.f:48.f);
 float w=frontend_run_width(sp);
 float nx=w>0?cx-w*f*hx*.5f:cx+(x-ox)*f*hx;
 float ny=cy+(y-oy)*f*hy;
 STF32(sp+12,title_unx(nx));STF32(sp+16,title_uny(ny));STF32(sp+28,sx*f);STF32(sp+32,sy*f);
 static bool marked;if(kind==1&&!marked){marked=true;vlog("[PROFILE] native keyboard ready; original OK anchor=%.1f,%.1f (no profile text logged)\n",(double)ox,(double)oy);}
 return true;
}

/* The original profile's actual mouse click test walks 16-byte rects from
   game+0x130..+0x134 (5a0330). Only remap to a rect containing the verified
   original OK FEText anchor, never guess any other button. */
bool usm_profile_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!profile_game_context())return false;
 if(abs(*x-atomic_load(&profile_ok_x))>72||abs(*y-atomic_load(&profile_ok_y))>40){*x=-32;*y=-32;return true;}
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


/* Optional UX: accept only the localized native DEFAULT_PLAYER observed
   in a newly armed sandbox, with unchanged selected glyph and exact original
   name bytes. Feed verified original OK rectangle as a real native tap. */
static FreeProfileAuto free_profile;
#define FREE_PROFILE_OWNER UINT64_C(0x4652454550524f46)
void usm_free_profile_arm(void){if(usm_free_mode_active())free_profile_arm(&free_profile,usm_now_ns());}
void usm_free_profile_tick(void){
 if(free_profile.phase==AUTO_IDLE||free_profile.phase==AUTO_DONE)return;
 uint64_t now=usm_now_ns();bool active=usm_free_mode_active(),stable=active&&profile_game_context();
 uint8_t bytes[8]={0};uint16_t sel=UINT16_MAX;uint32_t actor=0;
 if(stable){uint32_t p=LD32(profile_actor+0xec);if(!title_mem(p,8)||LD32(profile_actor+0xe8)!=8u)stable=false;else{actor=profile_actor;sel=LD16(actor+0x138);for(unsigned i=0;i<8;i++)bytes[i]=LD8(p+i);}}
 pthread_mutex_lock(&profile_key_lock);bool key_idle=profile_keys.count==0;pthread_mutex_unlock(&profile_key_lock);
 USMNativeMsg pending;bool idle=key_idle&&!usm_pad_native_pointer_peek(&pending,0,0,0,false);
 FreeProfileAction action=free_profile_tick(&free_profile,now,active,stable,actor,sel,bytes,idle);
 if(action==AUTO_NONE)return;
 bool ok=false;uint32_t ms=(uint32_t)(now/1000000ull);
 if(action==AUTO_POINTER_CANCEL){
   usm_pad_native_pointer_finish(FREE_PROFILE_OWNER,.5f,374.f/480.f,false,ms);
 }else{
   int32_t x=320,y=374;
   bool hit=active&&stable&&usm_profile_map_cursor(&x,&y)&&x>=0&&y>=0;
   if(action==AUTO_POINTER_DOWN&&hit){ok=usm_pad_native_pointer_begin(FREE_PROFILE_OWNER,.5f,374.f/480.f,ms);if(ok)vlog("[FREE] exact original DEFAULT_PLAYER verified; native OK down queued\n");}
   else if(action==AUTO_POINTER_UP){
      ok=usm_pad_native_pointer_finish(FREE_PROFILE_OWNER,.5f,374.f/480.f,hit,ms)&&hit;
      if(ok)vlog("[FREE] exact original DEFAULT_PLAYER verified; native OK up queued\n");
   }
 }
 free_profile_action_result(&free_profile,action,ok,now);
}
/* Title row Options enters native 5a6d70. This exact manager lives on original
   guest stack and is published in 965de0; normal exit clears both flag and ptr.
   SetRect already multiplies fitted logical coords by manager+2c/+30. */
bool usm_pc_options_map_cursor(int32_t*x,int32_t*y){
 if(!x||!y||!title_mem(0x965c21u,1)||!LD8(0x965c21u)||!title_mem(0x965de0u,4))return false;
 uint32_t m=LD32(0x965de0u);if(!title_mem(m,0x34)||LD32(m)!=0x88ebacu)return false;
 float sx=LDF32(m+0x2c),sy=LDF32(m+0x30);
 if(!isfinite(sx)||!isfinite(sy)||sx<=0||sy<=0||sx>32||sy>32)return false;
 float xx=*x*sx,yy=*y*sy;if(xx<-32768||xx>32767||yy<-32768||yy>32767)return false;
 *x=(int32_t)lroundf(xx);*y=(int32_t)lroundf(yy);
 static bool marked;if(!marked){marked=true;vlog("[PCOPTIONS] native manager canvas scales=%.4f,%.4f\n",(double)sx,(double)sy);}
 return true;
}

void f_779c40(Ctx*c){
 panel_mini_text(c,c->esp);
 r8_qte_visible_text(c,c->esp);
 uint32_t sp=c->esp,save[4],original_text=0;bool changed=false,text_changed=false;
 if(title_mem(sp,36)){save[0]=LD32(sp+12);save[1]=LD32(sp+16);save[2]=LD32(sp+28);save[3]=LD32(sp+32);unsigned phase=r8_loading_text(c,sp);if(phase==1)changed=r11_loading_text_reflow(sp);if(phase==2){static uint32_t prompt;static char last_lang;extern char g_lang_letter;char lang=g_lang_letter;const char*localized=lang=='f'?"TOUCHEZ POUR JOUER":lang=='g'?"ZUM STARTEN TIPPEN":lang=='s'?"TOCA PARA EMPEZAR":lang=='i'?"TOCCA PER INIZIARE":"TAP TO START";if(!prompt){void*p=guest_alloc(32);if(p)prompt=GA(p);}if(prompt){if(last_lang!=lang){memset(H(prompt),0,32);memcpy(H(prompt),localized,strlen(localized)+1);last_lang=lang;}original_text=LD32(sp+8);float oldw=frontend_run_width(sp);ST32(sp+8,prompt);float neww=frontend_run_width(sp);if(oldw>0&&neww>0){float f=fminf(1.f,oldw*1.35f/neww),x=LDF32(sp+12);STF32(sp+28,LDF32(sp+28)*f);STF32(sp+32,LDF32(sp+32)*f);STF32(sp+12,fmaxf(20.f,fminf(620.f-neww*f,x+(oldw-neww*f)*.5f)));}text_changed=true;}}changed=changed||text_changed||r8_mini_text(c,sp)||pause_text_reflow(c,sp)||title_text_reflow(c,sp)||profile_text_reflow(c,sp)||load_text_reflow(c,sp)||tutorial_text_reflow(c,sp);}
 title_original_779c40(c);
 if(text_changed)ST32(sp+8,original_text);
 if(changed){ST32(sp+12,save[0]);ST32(sp+16,save[1]);ST32(sp+28,save[2]);ST32(sp+32,save[3]);}
}

/* Only historical marker of exact original modal with currently invalid actor. */
bool usm_panel_dead_tutorial_mark(void){
 return panel_sense_header&&panel_dead_mark(usm_now_ns(),tutorial_seen,atomic_load(&usm_direct_menu_seen),tutorial_valid(tutorial_actor));
}
