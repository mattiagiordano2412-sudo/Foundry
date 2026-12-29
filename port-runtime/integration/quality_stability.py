"""One fixed startup scene target; disable out-of-order legacy frame generation.
Apply to final options and coherent (single-target) renderer sources."""
def one(s,a,b):
 assert s.count(a)==1,(a,s.count(a))
 return s.replace(a,b)
def options(s):
 s=one(s,'#include "options_menu.h"','#include "options_menu.h"\n#include "quality_profile.h"')
 s=one(s,'mobile_default[3]={0,1,0}', 'mobile_default[3]={USM_QUALITY_DEFAULT,1,0}')
 # Do not change setting IDs/choices, only the fallback on a new install.
 a='{"Internal resolution", 0, 3, {"Balanced", "HD", "Max"}, "Save + restart. HD and Max need more GPU memory."}'
 b='{"Internal resolution", USM_QUALITY_DEFAULT, 3, {"Balanced", "HD", "Max"}, "Save + restart. HD default; Balanced saves GPU work."}'
 s=one(s,a,b)
 # The current shader is an adaptive sharpening filter, not an actual
 # FSR/EASU reconstruction or bicubic resampler. Preserve old 3 as mild.
 s=one(s,'{"Upscale / sharp", 0, 4, {"Bilinear", "Bicubic Sharp", "FSR 1.0", "FSR Ultra"}, "Adaptive contrast sharpening & image reconstruction"}',
         '{"Upscale / sharp", 0, 3, {"Bilinear", "Mild sharp", "Strong sharp"}, "Contrast sharpening before bilinear upscale; not FSR."}')
 s=one(s,'if (v >= 0 && v < s_graphics_rows[5].num_opts) s_graphics_rows[5].cur = v;',
         'if(v>=0&&v<=3)s_graphics_rows[5].cur=v==3?1:v;')
 s=one(s,'{"Frame rate cap", 1, 5, {"20 FPS", "30 FPS", "40 FPS", "60 Interp.", "60 Native"}, "Interp: 30 real + 30 blended. Native: 60 real frames."}',
         '{"Frame rate cap", 1, 4, {"20 FPS", "30 FPS", "60 Interp.", "60 Native"}, "30 recommended. Both 60 modes experimental."}')
 s=one(s,'{"Frame Generation", 0, 2, {"Off", "On (+10 FPS)"}, "Adds 10 intermediate frames to a 30 FPS base."}',
         '{"Legacy frame generation", 0, 1, {"Off"}, "Old +10 mode removed; it displayed frames out of order."}')
 a=s.index('int options_get_fps_cap(void) {')
 b=s.index('/* "Render scale":',a)
 s=s[:a]+'''int options_get_fps_cap(void) {return usm_fps_mode_cap(s_perf_rows[0].cur);}
int options_fps_native(void) {return usm_fps_mode_native(s_perf_rows[0].cur);}
int options_get_frame_gen(void) {return usm_fps_mode_interp(s_perf_rows[0].cur);}

'''+s[b:]
 s=one(s,'s_perf_rows[0].cur, s_perf_rows[1].cur, s_perf_rows[2].cur, s_perf_rows[3].cur, s_perf_rows[4].cur);',
         'usm_fps_pref_save(s_perf_rows[0].cur), 0, s_perf_rows[2].cur, s_perf_rows[3].cur, s_perf_rows[4].cur);')
 s=one(s,'if (v >= 0 && v < s_perf_rows[0].num_opts) s_perf_rows[0].cur = v;',
         'if(v>=0&&v<=4)s_perf_rows[0].cur=usm_fps_pref_load(v);')
 s=one(s,'if (v >= 0 && v < s_perf_rows[1].num_opts) s_perf_rows[1].cur = v;',
         's_perf_rows[1].cur=0; /* Legacy out-of-order generation disabled. */')
 return s

def gl(s):
 s=one(s,'#include "pad.h"','#include "pad.h"\n#include "quality_profile.h"')
 # Eliminate every legacy +10 submission, not merely the menu route.
 a=s.index('    /* FRAME GENERATION: Generate at most 10')
 b=s.index('    apply_render_scale();',a)
 s=s[:a]+'    /* Legacy post-current interpolation removed: A,B,mid(A,B) was out of order. */\n\n'+s[b:]
 # Carry the actual recording-side render evidence through the command
 # buffer. Reading a mutable guest pointer or recording-side global on
 # the render thread could observe a different frame. Require affirmative
 # full-world draws and reject actual observed loading/menu/mini/QTE.
 s=one(s,'static void present_(void) {','static void present_(bool world_recorded) {')
 s=one(s,'case C_PRESENT: present_(); break;','case C_PRESENT: {\n            uint32_t world=0;if(h->size>=4)memcpy(&world,q,4);present_(world==1);break;\n        }')
 s=one(s,'    g_world_draws = 0;\n    push(C_PRESENT, 0);','''    extern bool usm_loading_active(void),usm_mini_hint_active(void),usm_direct_menu_active(void),usm_tutorial_pointer_active(void);
    bool interp_world=options_get_fps_cap()==60&&!options_fps_native()
       && g_world_draws>=24 && g_main->rs[28] && !g_cutscene
       && usm_pad_context_mode()==USM_TOUCH_WORLD && !usm_pad_menu_is_open()
       && !usm_loading_active() && !usm_mini_hint_active()
       && !usm_direct_menu_active() && !usm_tutorial_pointer_active()
       && !usm_pad_escape_target(NULL);
    g_world_draws = 0;
    uint32_t *present_cmd=push(C_PRESENT,8);present_cmd[0]=interp_world?1u:0u;present_cmd[1]=0;''')
 # Explicit interp60 cannot blend over a scene boundary or stale frame.
 before='''    int grade = ios_grade_enabled();'''
 after='''    static bool prior_interp_world=false;
    bool interp_world=interp60&&world_recorded&&usm_pad_context_mode()==USM_TOUCH_WORLD&&!options_menu_is_open();
    bool interp_adjacent=prior_interp_world;
    prior_interp_world=interp_world;
    int grade = ios_grade_enabled();'''
 s=one(s,before,after)
 s=one(s,'if (interp60 && s_frame_textures_ready >= 2 && s_framegen_prog && s_post_prog) {',
         'if (usm_interp_can_present(interp60,interp_world,interp_adjacent,real_delta_us,s_frame_textures_ready) && s_framegen_prog && s_post_prog) {')
 # Explicit-only frame interpolation must also stop following a resize or
 # failed presentation. Existing resize clears s_frame_textures_ready.
 s=one(s,'    if (need_post_or_fg) {\n        ensure_frame_textures',
         '    if (need_post_or_fg) {\n        if(interp60&&(!interp_world||!interp_adjacent||real_delta_us>50000))s_frame_textures_ready=0;\n        ensure_frame_textures')
 # Fixed simulation timers unchanged: pace() and fps60.c are unmodified.
 return s
