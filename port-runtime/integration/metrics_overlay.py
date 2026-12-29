"""Measure successful real and generated swaps separately, no inflated FPS counter."""
def transform_gl(s):
 def exact(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a,s.count(a),n)
  s=s.replace(a,b)
 exact('#include "frame_metrics.h"','#include "frame_metrics.h"\n#include "pad.h"')
 exact('static USMFrameMetrics ios_perf;\nstatic void present_(void) {\n    usm_metrics_real(&ios_perf,usm_now_ns());', '''static USMFrameMetrics ios_perf,ios_perf_window;
static USMFrameReport ios_perf_last;
static uint64_t ios_perf_logged;
static int ios_perf_mode_key=-1;
USMFrameReport usm_ios_perf_get(void){return ios_perf_last;}
static void ios_perf_mode(int cap,int fg,int vsync,int interp){
    int mode=(cap&255)|((fg&3)<<8)|((vsync&3)<<10)|((interp&1)<<12)|((int)usm_pad_context_mode()<<13)|((int)usm_pad_menu_is_open()<<15);
    if(mode!=ios_perf_mode_key){ios_perf_mode_key=mode;usm_metrics_reset(&ios_perf);usm_metrics_reset(&ios_perf_window);ios_perf_last=(USMFrameReport){0};ios_perf_logged=0;}
}
static void ios_perf_swap(bool generated){
    uint64_t t=usm_now_ns();
    if(!generated){usm_metrics_real(&ios_perf,t);usm_metrics_real(&ios_perf_window,t);}
    usm_metrics_present(&ios_perf,t,generated);
    usm_metrics_present(&ios_perf_window,t,generated);
    if(ios_perf_window.present_ns>=UINT64_C(1000000000)){ios_perf_last=usm_metrics_report(&ios_perf_window);usm_metrics_reset(&ios_perf_window);}
    if(ios_perf.real_ns>=UINT64_C(60000000000)&&(!ios_perf_logged||t-ios_perf_logged>=UINT64_C(60000000000))){
        USMFrameReport r=usm_metrics_report(&ios_perf);
        vlog("iOS renderer real=%.2f display=%.2f p99(real)=%ums p99(display)=%ums generated=%llu real_hitches=%llu\\n",r.real_fps,r.present_fps,r.real_p99_ms,r.present_p99_ms,(unsigned long long)r.generated_presents,(unsigned long long)r.real_hitches);
        ios_perf_logged=t;
    }
}
static void present_(void) {''')
 exact('int interp60 = (cap == 60 && !options_fps_native());','int interp60 = (cap == 60 && !options_fps_native());\n    ios_perf_mode(cap,fg,vsync,interp60);')
 exact('usm_metrics_present(&ios_perf,usm_now_ns(),true);','ios_perf_swap(true);',2)
 exact('usm_metrics_present(&ios_perf,usm_now_ns(),false);','ios_perf_swap(false);')
 return s

def transform_options(s):
 a=s.index('    static uint64_t last_time = 0;',s.index('void options_menu_render('))
 b=s.index('    if (!g_open && !options_show_fps()) return;',a)
 s=s[:a]+s[b:]
 s=s.replace('void options_menu_render(uint32_t screen_w, uint32_t screen_h) {','#include "frame_metrics.h"\nextern USMFrameReport usm_ios_perf_get(void);\nvoid options_menu_render(uint32_t screen_w, uint32_t screen_h) {',1)
 a=s.index('        char fps_str[32];');b=s.index('        flush_verts(1);',a)
 s=s[:a]+'''        char fps_str[64];USMFrameReport fps=usm_ios_perf_get();
        if(fps.present_fps>0)snprintf(fps_str,sizeof fps_str,"REAL %.0f  DISPLAY %.0f",fps.real_fps,fps.present_fps);
        else snprintf(fps_str,sizeof fps_str,"MEASURING FPS...");
        float x=screen_w*.5f-146.0f,y=screen_h-38.0f;
        draw_rect(x,y,292.0f,30.0f,0.05f,0.05f,0.05f,0.68f);
        flush_verts(0);
        draw_text_fit(x+9.0f,y+4.0f,0.70f,274.0f,fps_str,0.8f,1.0f,0.8f,1.0f);
'''+s[b:]
 return s
