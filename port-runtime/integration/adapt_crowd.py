"""Generate isolated candidate runtime source from selected recovered runtime dir.
Usage: adapt_crowd.py <source-dir> <out-dir>. Source-only; does not modify inputs."""
from pathlib import Path
import sys
src,out=map(Path,sys.argv[1:]);out.mkdir(exist_ok=True,parents=True)
def patch(s,needle,repl):
 assert s.count(needle)==1,needle
 return s.replace(needle,repl)
s=(src/'options_menu.c').read_text()
s=patch(s,'{"Pedestrian & Traffic", 4, 5, {"None", "Very Low", "Medium (Vita)", "High", "Full"}, "City traffic and pedestrians density"}',
'{"Pedestrian & Traffic", 4, 6, {"None", "Very Low", "Medium (Vita)", "High", "Full", "Busy (Adaptive)"}, "Busy: next Free Roam entry; falls back under frame pressure."}')
s=patch(s,'static const float d[] = {0.0f, 0.2f, 0.5f, 0.8f, 1.0f};','static const float d[] = {0.0f, 0.2f, 0.5f, 0.8f, 1.0f, 1.0f};')
s=patch(s,'int idx = s_perf_rows[4].cur;\n    if (idx < 0 || idx >= 5) idx = 2;','int idx = s_perf_rows[4].cur;\n    if (idx < 0 || idx >= 6) idx = 2;')
s=patch(s,'void options_menu_cleanup(void)', 'bool options_crowd_busy(void){return s_perf_rows[4].cur==5;}\n\nvoid options_menu_cleanup(void)')
(out/'options_menu.c').write_text(s)
s=(src/'gl.c').read_text()
s=patch(s,'static USMFrameMetrics ios_perf,ios_perf_window;', '''#include "crowd_policy.h"
static _Atomic uint64_t usm_crowd_ready_ms;
static unsigned usm_crowd_good_windows;
bool usm_crowd_headroom(void){
 uint64_t m=atomic_load_explicit(&usm_crowd_ready_ms,memory_order_acquire);
 return usm_crowd_fresh(usm_now_ns()/1000000u,m);
}
static USMFrameMetrics ios_perf,ios_perf_window;''')
s=patch(s,'ios_perf_last=(USMFrameReport){0};ios_perf_logged=0;', 'ios_perf_last=(USMFrameReport){0};ios_perf_logged=0;usm_crowd_good_windows=0;atomic_store_explicit(&usm_crowd_ready_ms,0,memory_order_release);')
s=patch(s,'ios_perf_last=usm_metrics_report(&ios_perf_window);usm_metrics_reset(&ios_perf_window);',
'''ios_perf_last=usm_metrics_report(&ios_perf_window);
      unsigned target=options_get_fps_cap();if(target==60&&!options_fps_native())target=30;
      usm_crowd_good_windows=usm_crowd_window_count(usm_crowd_good_windows,usm_crowd_good_window(target,ios_perf_last.real_fps,ios_perf_last.real_p95_ms,ios_perf_last.real_p99_ms));
      atomic_store_explicit(&usm_crowd_ready_ms,usm_crowd_good_windows==USM_CROWD_WARM_WINDOWS?t/1000000u:0,memory_order_release);
      usm_metrics_reset(&ios_perf_window);''')
(out/'gl.c').write_text(s)
s=(src/'native.c').read_text()
needle='float density_cap(void);  /* d3d9_null.c: the Options menu\'s "Pedestrian & Traffic" or density.txt */'
s=patch(s,needle,needle+'''
#include "crowd_policy.h"
#include "android_heap.h"
#include "freeroam_session_mode.h"
#include "pad.h"
extern bool options_crowd_busy(void),usm_crowd_headroom(void);
unsigned usm_ped_pool_limit(void){
 return usm_crowd_pool_limit(usm_free_mode_active(),options_crowd_busy(),native_off()!=0);
}
static bool usm_crowd_span(uint32_t a,uint32_t n){return a&&n&&a<0x80000000u&&n<=0x80000000u-a&&usm_heap_contains(H(a))&&usm_heap_contains(H(a+n-1));}
static bool usm_crowd_world_safe(void){
 extern bool usm_loading_active(void),usm_tutorial_pointer_active(void),usm_direct_menu_active(void);
 if(!usm_free_mode_active()||usm_pad_context_mode()!=USM_TOUCH_WORLD||usm_pad_menu_is_open()||
    usm_loading_active()||usm_tutorial_pointer_active()||usm_direct_menu_active()||
    LD8(0x96ff99u)||LD8(0x96ff9au))return false;
 uint32_t manager=LD32(0x968518u),world=LD32(0x95c770u);
 if(!usm_crowd_span(manager,0x44)||LD32(manager+0x3c)||LD32(manager+0x40)||!usm_crowd_span(world,0x234))return false;
 uint32_t hero=LD32(world+0x230u);return usm_crowd_span(hero,0x90)&&LD32(hero)==0x8846d0u;
}
static unsigned usm_crowd_current_pool(void){
 uint32_t b=LD32(0x96d274u),e=LD32(0x96d278u);
 return b&&e>=b&&(e-b)%4u==0?(e-b)/4u:0;
}
''')
s=patch(s,'    if (d > cap) STF32(a, cap);','''    unsigned pool=usm_crowd_current_pool();
    if(pool==USM_CROWD_BUSY){
      bool extra=options_crowd_busy()&&cap==1.f&&g_slow<4&&usm_crowd_world_safe()&&usm_crowd_headroom();
      STF32(a,usm_crowd_scalar(d,cap,pool,extra));
    }else if(d>cap)STF32(a,cap);''')
(out/'native.c').write_text(s)
