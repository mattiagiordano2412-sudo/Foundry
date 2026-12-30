/* Native 60 FPS: the game's frame timer is a fixed-step accumulator.
   Its constructor (0x582100) is called as timer(30.0, 30.0) at 0x5ac38d, which stores
     +0x28 / +0x2c  the two rates (floats)
     +0x30 / +0x34  1 / rate: the shortest and longest step the timer hands to the logic tick (0x5821d0 returns the
                    longest if that much time is owed, else all the owed time if at least the shortest, else -1 / 0)
   so with 30/30 gameplay ticks at a fixed 1/30 s. With "60 FPS (Native)" selected the live timer (guest pointer
   in 0x965bf0) is switched to steps of 1/60 .. 1/30: a frame that misses 60 gets one longer tick, so the game
   keeps real-time speed without alternating between one and two ticks. Switching back restores 30/30.
   Hooked on the render frame f_73ea70 (already a native.txt entry, so no recompile is needed: this strong definition
   replaces the generated weak pass-through). */
#include "usm_android.h"
#include "options_menu.h"
#include "pad.h"
#include "android_heap.h"
/* Exact-build HUD slot, read-only observational telemetry. Guest arena bounds
   guard both endpoints; a stale/invalid slot never restricts input. */
static bool usm_hero_span(uint32_t addr,uint32_t len){
    return addr&&len&&addr<0x80000000u&&len<=0x80000000u-addr&&usm_heap_contains(H(addr))&&usm_heap_contains(H(addr+len-1));
}
static int usm_hero_observe(void){
    if(!usm_hero_span(0x937b18u,4))return -1;
    uint32_t root=LD32(0x937b18u);
    if(!usm_hero_span(root,0x10))return -1;
    uint32_t hud=LD32(root+0xc);
    if(!usm_hero_span(hud,0x3c))return -1;
    uint32_t slot=LD32(hud+0x38),count=LD32(hud+0x34);
    if(slot>=6||slot>=count||count>13)return -1;
    uint32_t group=LD32(hud+slot*4);
    return usm_hero_span(group,4)?(int)slot:-1;
}

#include "hero_motion.h"
static int usm_actual_swing_observe(void){
    if(!usm_hero_span(0x95c770u,4))return -1;
    uint32_t world=LD32(0x95c770u);if(!usm_hero_span(world,0x234))return -1;
    uint32_t hero=LD32(world+0x230u);if(!usm_hero_span(hero,0x90))return -1;
    uint32_t info=LD32(hero+0x8cu);if(!usm_hero_span(info,0x424))return -1;
    uint32_t vt=LD32(info);if(vt!=0x87ead8u||!usm_hero_span(vt+0x44u,4))return -1;
    return usm_motion_classify(vt,LD32(vt+0x44u),LD32(info+0x420u),LD32(info+0x0cu));
}
extern bool usm_touch_take_menu(void);
extern uint64_t usm_loading_frame_begin(void);
extern void usm_loading_frame_end(uint64_t);

void fo_73ea70(Ctx* c);
void d3d_frame_fixups(void);  /* d3d9_null.c: density cap, aspect, no fog in cutscenes */

#define GT_PTR   0x965bf0u

/* The game's main loop (0x5d6fc0) does, per pass, EITHER one logic tick OR one render:
     t = timer();                         0x5821d0, QueryPerformanceCounter based
     while (t == 0) { Sleep(0); t = timer(); }   busy-waits for the next 1/30 s step
     if (t > 0) logic tick (dt = t) else render (0x73ea70)
   The timer (struct at [0x965bf0]):
     +0x00 / +0x08  QPC frequency / last QPC reading (qwords)      +0x10 / +0x14  pause counters (non-zero: no steps)
     +0x24  QPC available                                           +0x30 / +0x34  step (1 / rate)
     +0x38  "already said -1" flag (then it returns 0: the spin)   +0x3c  real time this second  +0x40  logic time this second
   A step is handed out when real time is a whole step ahead of logic time (+0x3c >= +0x40 + step). So the game paces itself
   on its own clock, and its ticks drift against the display's vsync: right on the boundary, a frame's jitter decides whether
   it gets a tick or not, which is the stutter at 30 even when every frame is shown for exactly 33.3 ms. And while it waits it
   spins Sleep(0) on a fast core for the rest of the frame (heat, then throttling in the city).
   When gl.c paces the frames at the game's rate (g_pace_locked), after each render the timer's logic time is set to one
   step behind real time, so the next call hands out exactly one step at once: one logic tick per displayed frame, no spin,
   the swap's wait paces the game. Guards: only when the frame really took most of a step (if the driver ignored the swap
   interval and frames came at 60, the game would otherwise run double speed). A frame that took clearly longer than one
   step is left to the game's own timer: handing it only one step would drop the rest and run the game in slow motion.
   <save>/frame_pacing.txt = 0 turns this off with the rest of the pacing. */
extern volatile int g_pace_locked;  /* gl.c */
static void tie_timer_to_frames(uint32_t t) {
    static uint64_t prev_ns;
    uint64_t now_ns = usm_now_ns(), frame_ns = now_ns - prev_ns;  /* since the last render */
    prev_ns = now_ns;
    if (!g_pace_locked || !t || !LD32(t + 0x24)) return;      /* QPC path only */
    if (LD32(t + 0x10) | LD32(t + 0x14)) return;               /* paused: no steps anyway */
    uint64_t freq = (uint64_t)LD32(t + 0) | (uint64_t)LD32(t + 4) << 32;
    uint64_t last = (uint64_t)LD32(t + 8) | (uint64_t)LD32(t + 12) << 32;
    if (!freq) return;
    uint64_t now = now_ns / 1000ull * freq / 1000000ull;  /* the QueryPerformanceCounter shim's clock */
    float step = LDF32(t + 0x30);  /* the shortest step: one displayed frame at the target rate */
    if (!(step > 0.0f && step < 0.2f)) return;
    float real = LDF32(t + 0x3c) + (now > last ? (float)((double)(now - last) / (double)freq) : 0.0f);
    float logic = LDF32(t + 0x40);
    float debt = real - logic;
    /* judged by this frame's own length, so time left over from an earlier hitch is dropped here instead of staying on
       the boundary and giving alternate frames two ticks */
    float frame = (float)((double)frame_ns / 1e9);
    if (frame < 0.75f * step || frame >= 1.15f * step || debt < 0.75f * step || debt >= 2.25f * step) return;
    STF32(t + 0x40, real - step - 2e-5f);  /* a hair under: the float sum must not land a ulp past real time */
}
#define F30      30.0f
#define F60      60.0f

void f_73ea70(Ctx* c) {
    d3d_frame_fixups();
    static uint32_t patched;   /* guest address of the timer we switched to 60 */
    uint32_t t = LD32(GT_PTR);
    if (t) {
        float rate = LDF32(t + 0x28);
        if (options_fps_native()) {
            if (rate == F30) {
                STF32(t + 0x28, F60), STF32(t + 0x2c, F30);
                STF32(t + 0x30, 1.0f / F60), STF32(t + 0x34, 1.0f / F30);
                patched = t;
            }
        } else if (patched == t && rate == F60) {
            STF32(t + 0x28, F30), STF32(t + 0x2c, F30);
            STF32(t + 0x30, 1.0f / F30), STF32(t + 0x34, 1.0f / F30);
            patched = 0;
        }
    }
    /* 73ea86 checks this flag before the alternate no-world-render return.
       Only the normal path reaches actual D3D Present at 73eb28. */
    bool normal_world_render=!LD8(0x96f7c0u);
    uint64_t loading_epoch=usm_loading_frame_begin();
    fo_73ea70(c);
    if(normal_world_render)usm_loading_frame_end(loading_epoch);
    usm_pad_context_scene(usm_touch_take_menu(),LD8(0x96feb8+0xe1)||LD8(0x96feb8+0xe2));
    usm_pad_guest_frame();
    int slot=usm_pad_context_mode()==USM_TOUCH_WORLD?usm_hero_observe():-1;
    static int last_slot=-2;
    usm_pad_hero_slot(slot);
    /* Actual original motion, not whether the user happens to hold a raw trigger. */
    extern bool usm_loading_active(void),usm_tutorial_pointer_active(void),usm_direct_menu_active(void);
    bool motion_scene=normal_world_render&&usm_pad_context_mode()==USM_TOUCH_WORLD&&
      !LD8(0x96ff99u)&&!LD8(0x96ff9au)&&!usm_pad_menu_is_open()&&
      !usm_loading_active()&&!usm_tutorial_pointer_active()&&!usm_direct_menu_active();
    usm_pad_observe_swing(motion_scene?usm_actual_swing_observe():-1);

    if(slot!=last_slot){last_slot=slot;vlog("iOS HUD hero slot observation: %d (telemetry only)\n",slot);}

    tie_timer_to_frames(LD32(GT_PTR));
}

/* Private FreeRoam-only experiment. All original native geometry checks still
 * run. Do not write hero, wall, camera, animation or controller guest fields. */
#include "wall_native_gate.h"
extern bool usm_free_mode_active(void);
static WallNativeGate wall_native_gate;
void usm_wall_auto_reject(void){wall_native_reset(&wall_native_gate);}
static bool wall_auto_owner(uint32_t hero){
 extern bool usm_loading_active(void),usm_tutorial_pointer_active(void),usm_direct_menu_active(void);
 if(!usm_free_mode_active()||usm_pad_context_mode()!=USM_TOUCH_WORLD||usm_pad_menu_is_open()||
    usm_loading_active()||usm_tutorial_pointer_active()||usm_direct_menu_active()||
    LD8(0x96ff99u)||LD8(0x96ff9au)||LD8(0x96f7c0u)||usm_pad_actual_combat())return false;
 uint32_t mgr=LD32(0x968518u),world=LD32(0x95c770u);
 if(!usm_hero_span(mgr,0x44)||LD32(mgr+0x3cu)||LD32(mgr+0x40u)||!usm_hero_span(world,0x234)||LD32(world+0x230u)!=hero||!usm_hero_span(hero,0x90)||LD32(hero)!=0x8846d0u)return false;
 uint32_t info=LD32(hero+0x8cu);if(!usm_hero_span(info,0x424)||LD32(info)!=0x87ead8u||LD32(info+0x420u)!=1u||LD32(info+0x0cu)!=1u)return false;
 /* Same genuine local touch controls, no synthetic Action. Do not auto-run
    during manual button input (low 16 bits), backwards, or sideways-only. */
 USMPad p=usm_pad_snapshot();if(p.buttons&0xffffu||p.ly<24000||fabsf((float)p.lx)>.6f*(float)p.ly)return false;
 return true;
}
bool usm_wall_auto_probe(uint32_t hero){bool ok=wall_auto_owner(hero);if(!ok)usm_wall_auto_reject();return ok;}
bool usm_wall_auto_commit(uint32_t hero,float dist,float nx,float ny,float nz){
 if(!wall_auto_owner(hero)){usm_wall_auto_reject();return false;}
 uint32_t pose=LD32(hero+0x14u);if(!usm_hero_span(pose,0x3c)){usm_wall_auto_reject();return false;}
 extern uint64_t usm_now_ns(void);uint64_t t=usm_now_ns();
 bool ok=wall_native_ready(&wall_native_gate,hero,t,LDF32(pose+0x30u),LDF32(pose+0x34u),LDF32(pose+0x38u),dist,nx,ny,nz);
 return ok;
}
