#!/usr/bin/env python3
"""Deterministic source-only Darwin adaptation of audited GPL Android runtime; no game code generated here."""
from pathlib import Path
import shutil,sys
base=Path(__file__).resolve().parents[2]; src=base/'upstream/src/android'; dst=base/'ios-runtime-draft'
if dst.exists(): raise SystemExit('destination exists; preserve original draft')
shutil.copytree(src,dst)

def exactly(s,a,b,n=1):
 assert s.count(a)==n,(a,s.count(a),n)
 return s.replace(a,b)
def edit(f,fn):
 p=dst/f;p.write_text(fn(p.read_text()))
for p in dst.glob('*.[ch]'):
 s=p.read_text();s=s.replace('#include <malloc.h>','#include <malloc/malloc.h>');s=s.replace('#ifdef __ANDROID__','#if defined(USM_IOS)');p.write_text(s)
edit('android_compat.h',lambda s:exactly(s,'#include <dirent.h>','#include <dirent.h>\n#include "platform_sync.h"\n#include <limits.h>\nstatic inline int usm_thread_id(void){uint64_t id=0;pthread_threadid_np(NULL,&id);return (int)(id&INT_MAX);}\n#define gettid() usm_thread_id()'))
edit('android_heap.c',lambda s:exactly(exactly(s,'#include "android_heap.h"','#include "android_heap.h"\n#define malloc_usable_size malloc_size\nstatic void* usm_system_memalign(size_t align,size_t size){void*p=NULL;return posix_memalign(&p,align,size)?NULL:p;}\n#define memalign usm_system_memalign'),'MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE','MAP_PRIVATE | MAP_ANON'))
(dst/'cpu_affinity.c').write_text('#include <pthread.h>\n#include "usm_android.h"\nvoid usm_prefer_big_cores(const char*who){int e=pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE,0);vlog("iOS QoS %s: %d\\n",who,e);}\n')
# Preserve Android runtime's sound mixer but replace AAudio transport with actual iOS AudioQueue bridge.
def sound(s):
 s=exactly(s,'#include <aaudio/AAudio.h>','#include "USMAudio.h"')
 i=s.index('static AAudioStream* open_stream(void)');j=s.index('static void* mixer_thread',i)
 s=s[:i]+'static USMAudio* open_stream(void){return usm_audio_open();}\n\n'+s[j:]
 s=exactly(s,'AAudioStream* stream = NULL;','USMAudio* stream = NULL;')
 s=exactly(s,'AAudioStream_requestPause(stream), running = 0','usm_audio_pause(stream), running = 0')
 s=exactly(s,'AAudioStream_requestStart(stream);\n            running = 1;','if(!usm_audio_start(stream)){usm_audio_close(stream);stream=NULL;continue;}\n            running = 1;')
 s=exactly(s,'aaudio_result_t w = AAudioStream_write(stream, g_aud_mem, GRAIN, 200 * 1000 * 1000ll);','int w = usm_audio_write(stream,g_aud_mem,200 * 1000 * 1000ll)?GRAIN:-1;')
 s=exactly(s,'vlog("sound: AAudio write failed (%s), reopening\\n", AAudio_convertResultToText(w));','vlog("iOS audio write failed, reopening\\n");')
 s=exactly(s,'AAudioStream_close(stream);','usm_audio_close(stream);')
 return s
edit('sound.c',sound)
# Bink movie playback uses only the user's supplied movie files. Native audio output instead of upstream silent drain.
def bink(s):
 s=exactly(s,'#include <string.h>','#include <string.h>\n#include <stdatomic.h>\n#include "USMAudio.h"\n#include "pcm_ring.h"')
 s=exactly(s,'static volatile int g_mrun, g_mdone;','static _Atomic int g_mrun, g_mdone;')
 s=exactly(s,'static volatile uint32_t g_aw, g_ar;','static _Atomic uint32_t g_aw, g_ar;')
 s=exactly(s,'static volatile uint32_t g_seq;','static _Atomic uint32_t g_seq;')
 i=s.index('static void* audio_main(void* a)');j=s.index('static AVCodecContext* codec(',i)
 s=s[:i]+r'''static void* audio_main(void* a) {
    (void)a;
    const unsigned grain=USM_GRAIN,rate=48000;
    double step=(double)g_arate/rate,pos=0;
    int16_t pcm[USM_GRAIN*2];
    USMAudio *stream=usm_audio_open();
    if(!stream||!usm_audio_start(stream)){if(stream)usm_audio_close(stream);vlog("movie: native audio unavailable\n");return NULL;}
    while(atomic_load(&g_mrun)) {
        const uint32_t rd=atomic_load(&g_ar),wr=atomic_load(&g_aw);
        uint32_t need=(uint32_t)(pos+grain*step)+1;
        if((wr-rd)/2>=need) {
            for(unsigned k=0;k<grain;k++){
                double x=pos+k*step;uint32_t j=(uint32_t)x;float f=(float)(x-j);
                for(unsigned c=0;c<2;c++){
                    int16_t v0=g_af[(rd+2*j+c)&(AF_N-1)],v1=g_af[(rd+2*(j+1)+c)&(AF_N-1)];
                    pcm[2*k+c]=(int16_t)(v0+(v1-v0)*f);
                }
            }
            double end=pos+grain*step;uint32_t whole=(uint32_t)end;
            pos=end-whole;atomic_store(&g_ar,rd+2*whole);
        } else if(atomic_load(&g_mdone)) break;
        else {g_under++;memset(pcm,0,sizeof pcm);}
        if(!usm_audio_write(stream,pcm,200000000LL)){vlog("movie: native audio queue failed\n");break;}
    }
    usm_audio_close(stream);
    return NULL;
}
'''+s[j:]
 return s
edit('bink.c',bink)

# Keep renderer, change actual EGL adapter, real framebuffer mapping, semaphore and time primitives.
def gl(s):
 s=exactly(s,'#include <semaphore.h>','#include "platform_sync.h"\n#include "frame_metrics.h"\n#include <os/proc.h>')
 s=exactly(s,'static sem_t g_sem_done, g_sem_job;','static USMSem g_sem_done, g_sem_job;')
 for a,b,n in [('sem_wait(', 'usm_sem_wait(',2),('sem_post(', 'usm_sem_post(',2),('sem_init(&g_sem_done, 0, 1);','if(usm_sem_init(&g_sem_done,1))fatal("render semaphore init failed");',1),('sem_init(&g_sem_job, 0, 0);','if(usm_sem_init(&g_sem_job,0))fatal("render semaphore init failed");',1)]:s=exactly(s,a,b,n)
 i=s.index('static void sleep_until_ns(');j=s.index('/* the timer:',i)
 s=s[:i]+'static void sleep_until_ns(uint64_t t){usm_sleep_until_ns(t);}\n\n'+s[j:]
 s=exactly(s,'int lock = pacing_interval(cap, interp60, fg);','int lock = 0; /* iOS: use monotonic pacing, do not claim EGL swap-interval lock */')
 s=exactly(s,'g_pace_locked = g_pace_on > 0 && (cap == 30 || cap == 60 || (cap == 40 && fg > 0));','g_pace_locked = 0; /* preserve original game time until native timing is validated */')
 s=exactly(s,'long pages = sysconf(_SC_AVPHYS_PAGES), psz = sysconf(_SC_PAGESIZE);\n    if (pages > 0 && psz > 0) return (uint32_t)(((uint64_t)pages * (uint64_t)psz) >> 20);\n    return 3100;','return (uint32_t)(os_proc_available_memory() >> 20);')
 # Real and generated presentation tracked separately, but no virtual-device FPS claims.
 s=exactly(s,'static void present_(void) {','static USMFrameMetrics ios_perf;\nstatic void present_(void) {\n    usm_metrics_real(&ios_perf,usm_now_ns());')
 s=exactly(s,'eglSwapBuffers(s_display, s_surface);','if(eglSwapBuffers(s_display,s_surface))usm_metrics_present(&ios_perf,usm_now_ns(),true);',2)
 s=exactly(s,'if (!eglSwapBuffers(s_display, s_surface)) egl_sync_window(1);','if (!eglSwapBuffers(s_display, s_surface)) egl_sync_window(1); else usm_metrics_present(&ios_perf,usm_now_ns(),false);')
 return s
edit('gl.c',gl)
# Darwin has no Linux mallinfo. Sample the real allocator once per diagnostic interval.
def d3d_report(s):
 s=exactly(s,'        double f = n, ms = (double)(t - g_last) / 1000.0 / f;',
 """        double f = n, ms = (double)(t - g_last) / 1000.0 / f;
        malloc_statistics_t stats = {0};
        malloc_zone_statistics(NULL, &stats);
        const uint64_t heap_used = stats.size_in_use;
        const uint64_t tracked = (uint64_t)g_game_bytes + g_tex_bytes + g_vbuf_bytes + g_cmd_bytes;
        const int64_t other = (int64_t)heap_used - (int64_t)tracked;""")
 s=exactly(s,'(unsigned)(mallinfo().uordblks >> 20)','(unsigned)(heap_used >> 20)')
 s=exactly(s,'(int)((mallinfo().uordblks - g_game_bytes - g_tex_bytes - g_vbuf_bytes - g_cmd_bytes) >> 20)','(int)(other / 1048576)')
 return s
edit('d3d9_null.c',d3d_report)
# Preset directories are bundled assets, never both skin packs at once.
edit('texmod.h',lambda s:exactly(s,'int texmod_active(void);','void texmod_init_roots(const char* common,const char* skin);\nint texmod_active(void);'))
def texmods(s):
 i=s.index('void texmod_init(const char* dir, const char* dump_flag)')
 j=s.index('int texmod_active(void)',i)
 original=s[i:j]
 original=exactly(original,'void texmod_init(const char* dir, const char* dump_flag) {','static void texmod_init_internal(const char* dir,const char* skin,const char* dump_flag) {')
 original=exactly(original,'    snprintf(g_dir, sizeof g_dir, "%s", dir);','    snprintf(g_dir, sizeof g_dir, "%s", dir ? dir : "");')
 original=exactly(original,'    scan_dir(g_dir, 0, 1);   /* packs first, so a loose file (added later) wins on the same hash */\n    scan_dir(g_dir, 0, 0);','    if(dir){scan_dir(g_dir,0,1);scan_dir(g_dir,0,0);}\n    if(skin){scan_dir(skin,0,1);scan_dir(skin,0,0);}')
 original+='void texmod_init(const char* dir,const char* dump_flag){texmod_init_internal(dir,NULL,dump_flag);}\nvoid texmod_init_roots(const char* common,const char* skin){texmod_init_internal(common,skin,NULL);}\n'
 return s[:i]+original+s[j:]
edit('texmod.c',texmods)
edit('gl.c',lambda s:exactly(exactly(s,'#include "frame_metrics.h"','#include "frame_metrics.h"\n#include "mod_preset.h"'),'texmod_init(USM_DIR "texmod/", USM_DIR "texmod_dump.txt");','texmod_init_roots(usm_visual_common_dir(), usm_visual_skin_dir());'))
# Lightweight independently implemented color grade for the visual presets.
def remaster_grade(s):
 s=exactly(s,'static GLint s_pl[4], s_fl[6];','static GLint s_pl[5], s_fl[7];')
 s=exactly(s,'        "uniform int u_sharpen_mode;\\n"','        "uniform int u_sharpen_mode;\\n"\n        "uniform int u_color_grade;\\n"',2)
 shader='''        "vec3 usm_grade(vec3 rgb) {\\n"
        "    if (u_color_grade == 0) return rgb;\\n"
        "    vec3 x = clamp(rgb, 0.0, 1.0);\\n"
        "    vec3 contrast = mix(x, x*x*(3.0-2.0*x), 0.12);\\n"
        "    float l = dot(contrast, vec3(0.2126,0.7152,0.0722));\\n"
        "    return clamp(mix(vec3(l), contrast, 1.05), 0.0, 1.0);\\n"
        "}\\n"
'''
 a=s.index('    static const char* fs_post =');b=s.index('    GLuint v1 =',a)
 part=s[a:b];part=exactly(part,'        "void main() {\\n"',shader+'        "void main() {\\n"',2);s=s[:a]+part+s[b:]
 s=exactly(s,'fragColor = vec4(col, 1.0);','fragColor = vec4(usm_grade(col), 1.0);')
 s=exactly(s,'fragColor = vec4(gen, 1.0);','fragColor = vec4(usm_grade(gen), 1.0);')
 s=exactly(s,'s_pl[3] = glGetUniformLocation(s_post_prog, "u_sharpen_mode");','s_pl[3] = glGetUniformLocation(s_post_prog, "u_sharpen_mode");\n        s_pl[4] = glGetUniformLocation(s_post_prog, "u_color_grade");')
 s=exactly(s,'s_fl[5] = glGetUniformLocation(s_framegen_prog, "u_sharpen_mode");','s_fl[5] = glGetUniformLocation(s_framegen_prog, "u_sharpen_mode");\n        s_fl[6] = glGetUniformLocation(s_framegen_prog, "u_color_grade");')
 s=exactly(s,'glUniform1i(s_fl[5], sharp);','glUniform1i(s_fl[5], sharp);\n    glUniform1i(s_fl[6], usm_visual_preset_current()!=USM_VISUAL_ORIGINAL);')
 s=exactly(s,'int need_post_or_fg = (fg > 0 || fxaa > 0 || sharp > 0 || interp60);','int grade = usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;\n    int need_post_or_fg = (fg > 0 || fxaa > 0 || sharp > 0 || grade || interp60);')
 s=exactly(s,'if ((fxaa > 0 || sharp > 0 || gen60) && s_post_prog)','if ((fxaa > 0 || sharp > 0 || grade || gen60) && s_post_prog)')
 s=exactly(s,'glUniform1i(s_pl[3], sharp);','glUniform1i(s_pl[3], sharp);\n            glUniform1i(s_pl[4], grade);')
 # Sharpening denominator upstream can reach zero; preserve contrast but keep it strictly positive.
 s=exactly(s,'float strength = (u_sharpen_mode == 2) ? 0.35 : 0.20;','float strength = (u_sharpen_mode == 2) ? 0.22 : 0.16;')
 return s
edit('gl.c',remaster_grade)
# Boot validation uses original 30 Hz physics; keep the explicit 60 Hz choices. Never lower visual quality silently.
def quality_defaults(s):
 s=exactly(s,'{"Frame rate cap", 4, 5,','{"Frame rate cap", 1, 5,')
 s=exactly(s,'s_perf_rows[0].cur = 4; /* 60 FPS (Native) */','s_perf_rows[0].cur = 1; /* stock 30 Hz until native 60 validated */')
 s=exactly(s,'{"Distant characters", 1, 4,','{"Distant characters", 0, 4,')
 s=exactly(s,'{"Smoke & fire detail", 2, 4,','{"Smoke & fire detail", 0, 4,')
 s=exactly(s,'"Full rate", "Past 8 m (Default)"','"Full rate (Default)", "Past 8 m"')
 s=exactly(s,'"Full", "Half", "Third (Default)"','"Full (Default)", "Half", "Third"')
 s=exactly(s,'s_perf_rows[ANIM_ROW].cur = 1; /* past 8 m */','s_perf_rows[ANIM_ROW].cur = 0; /* full animation */')
 s=exactly(s,'s_perf_rows[SMOKE_ROW].cur = 2; /* a third */','s_perf_rows[SMOKE_ROW].cur = 0; /* full particles */')
 i=s.index('static void apply_gpu_tier_defaults(void)');j=s.index('void options_menu_init(void)',i)
 s=s[:i]+'''static void apply_gpu_tier_defaults(void) {
    // User chooses any performance tradeoff explicitly. Original assets remain full detail.
    vlog("iOS baseline defaults: full detail, stock 30 Hz; native 60 opt-in until validated.\\n");
}

'''+s[j:]
 return s
edit('options_menu.c',quality_defaults)
def quality_native(s):
 s=exactly(s,'        v = 3;\n        FILE* f = fopen(USM_DIR "smoke.txt"','        v = 1;\n        FILE* f = fopen(USM_DIR "smoke.txt"')
 s=exactly(s,'if (fscanf(f, "%d", &v) != 1 || v < 1) v = 3;','if (fscanf(f, "%d", &v) != 1 || v < 1) v = 1;')
 s=exactly(s,'        d = 8;\n        FILE* f = fopen(USM_DIR "anim_half.txt"','        d = 0;\n        FILE* f = fopen(USM_DIR "anim_half.txt"')
 s=exactly(s,'if (fscanf(f, "%f", &d) != 1 || d < 0) d = 8;','if (fscanf(f, "%f", &d) != 1 || d < 0) d = 0;')
 return s
edit('native.c',quality_native)




print('Draft transform finished; Apple compilation and actual linked game remain necessary. android_platform.c must be replaced before build.')
# Actual PE loading/import binding and Windows API shims stay the upstream implementation; remove the Java shell.
def platform(s):
 for inc in ('#include <jni.h>','#include <android/log.h>','#include <android/native_window_jni.h>'):
  s=exactly(s,inc,'')
 s=exactly(s,'#include <android/native_window.h>','#include <android/native_window.h>\n#include "ios_platform_api.h"\n#include "pad.h"\n#include "mod_preset.h"\n#include <CommonCrypto/CommonDigest.h>')
 i=s.index('static _Atomic uint64_t s_buttons;');j=s.index('/* ---------------------------------------------------------------------------------------------- logging */',i);s=s[:i]+s[j:]
 s=exactly(s,'__android_log_print(ANDROID_LOG_INFO, LOG_TAG, "%s", line);','fputs(line,stderr);')
 s=exactly(s,'__android_log_vprint(ANDROID_LOG_ERROR, LOG_TAG, fmt, ap);','vfprintf(stderr,fmt,ap);')
 s=exactly(s,'__android_log_vprint(ANDROID_LOG_DEBUG, LOG_TAG, fmt, ap);','vfprintf(stderr,fmt,ap);')
 i=s.index('void padUpdate(PadState* p)');j=s.index('/* ---------------------------------------------------------------------------------------------- game loading */',i)
 s=s[:i]+'''void padUpdate(PadState*p){USMPad n=usm_pad_snapshot();p->prev=p->cur;p->cur=n.buttons;p->l=(HidAnalogStickState){n.lx,n.ly};p->r=(HidAnalogStickState){n.rx,n.ry};}
static pthread_mutex_t g_win_lock=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_win_cond=PTHREAD_COND_INITIALIZER;
static ANativeWindow g_window={1280,720};static uint32_t g_win_gen=1;
static atomic_bool g_paused=true;static atomic_bool g_started=false;static atomic_bool g_ended=false;
volatile float g_refresh_hz=60.0f;
void usm_ios_game_set_active(bool active,float hz){pthread_mutex_lock(&g_win_lock);if(hz>=20&&hz<=240)g_refresh_hz=hz;atomic_store(&g_paused,!active||atomic_load(&g_ended));g_win_gen++;pthread_cond_broadcast(&g_win_cond);pthread_mutex_unlock(&g_win_lock);if(!active)usm_pad_reset();}
int usm_android_paused(void){return atomic_load(&g_paused);}
ANativeWindow*usm_android_wait_window(uint32_t*gen){pthread_mutex_lock(&g_win_lock);while(atomic_load(&g_paused))pthread_cond_wait(&g_win_cond,&g_win_lock);*gen=g_win_gen;pthread_mutex_unlock(&g_win_lock);return &g_window;}
int usm_android_window_changed(uint32_t*gen,ANativeWindow**out){pthread_mutex_lock(&g_win_lock);int changed=*gen!=g_win_gen;if(changed){*gen=g_win_gen;*out=atomic_load(&g_paused)?NULL:&g_window;}pthread_mutex_unlock(&g_win_lock);return changed;}
void usm_android_wait_foreground(void){pthread_mutex_lock(&g_win_lock);while(atomic_load(&g_paused))pthread_cond_wait(&g_win_cond,&g_win_lock);pthread_mutex_unlock(&g_win_lock);}
void usm_android_set_buffer_size(int w,int h){pthread_mutex_lock(&g_win_lock);g_window.width=w;g_window.height=h;g_win_gen++;pthread_mutex_unlock(&g_win_lock);}
static void terminate_thread(const char*reason) __attribute__((noreturn));
static void terminate_thread(const char*reason){if(!atomic_exchange(&g_ended,true)){usm_ios_game_set_active(false,0);usm_ios_session_end(reason);}pthread_exit(NULL);__builtin_unreachable();}
void usm_exit_process(void){terminate_thread("Game session ended. Restart the app before launching again.");}
void fatal(const char*msg){vcrash("FATAL: %s\\n",msg);terminate_thread(msg);}

'''+s[j:]
 s=exactly(s,'long sz = ftell(f);\n    fseek(f, 0, SEEK_SET);','long sz = ftell(f);\n    if(sz!=5926912L){fclose(f);return 0;}\n    fseek(f, 0, SEEK_SET);')
 # hash checked against the exact user supplied supported build, without changing its bytes or attempting to bypass a restriction
 h=bytes.fromhex('5d554ef69e8066eed9e327a4fe331992124aee6de16af54bd7ac5c5dcb0488b8')
 v=','.join(f'0x{x:02x}' for x in h)
 s=exactly(s,'fclose(f);\n\n    uint32_t pe',f'fclose(f);\n    static const unsigned char expected[32]={{{v}}};unsigned char digest[32];CC_SHA256(file,(CC_LONG)sz,digest);if(memcmp(digest,expected,32)){{free(file);return 0;}}\n    uint32_t pe')
 # Earlier private AOT translation deliberately retained original draw distance without optional graphics patches.
 i=s.index('    /* Far object distance (FusionFix');j=s.index('    vlog("USM.exe loaded',i);s=s[:i]+'    /* Original draw distance: no optional distance patch in this AOT build. */\n'+s[j:]
 i=s.index('/* NativeBridge.start(');s=s[:i]+'''bool usm_ios_game_start(const char*g,const char*s,int w,int h){if(!g||!s||g[0]!='/'||s[0]!='/'||strlen(g)>=sizeof g_game_dir||strlen(s)>=sizeof g_save_dir||w<160||h<90||w>4096||h>4096)return false;bool expected=false;if(!atomic_compare_exchange_strong(&g_started,&expected,true))return false;if(!core_seal_workers()){atomic_store(&g_started,false);return false;}usm_visual_preset_lock();
 snprintf(g_game_dir,sizeof g_game_dir,"%s",g);snprintf(g_save_dir,sizeof g_save_dir,"%s",s);g_screen_w=w;g_screen_h=h;g_window.width=w;g_window.height=h;
 pthread_attr_t attr;pthread_attr_init(&attr);pthread_attr_setstacksize(&attr,1024*1024);pthread_attr_setdetachstate(&attr,PTHREAD_CREATE_DETACHED);pthread_t t;int e=pthread_create(&t,&attr,boot_thread,NULL);pthread_attr_destroy(&attr);if(e){atomic_store(&g_started,false);return false;}return true;}
'''
 return s
edit('android_platform.c',platform)
print('Native loader draft generated; exact SHA checked before guest PE mapping; no JNI remains.')

from mobile_menu import transform as mobile_menu_transform
edit('options_menu.c',mobile_menu_transform)

# Context-aware HUD uses original menu/cutscene/movie signals, independent of graphics quality.
def hud_context(s):
 s=exactly(s,'void f_594df0(Ctx* c) {', '#include "pad.h"\n#include <stdatomic.h>\nstatic _Atomic uint64_t usm_touch_menu_seen;\nbool usm_touch_take_menu(void){return usm_pad_menu_recent(usm_now_ns(),atomic_load(&usm_touch_menu_seen));}\nvoid f_594df0(Ctx* c) {')
 s=exactly(s,'    uint32_t ra = LD32(c->esp);\n    Hud h;','    uint32_t ra = LD32(c->esp);\n    if(ra==0x6191f3u||ra==0x60c107u)atomic_store(&usm_touch_menu_seen,usm_now_ns());\n    Hud h;')
 return s
edit('hud_fix.c',hud_context)
def frame_context(s):
 s=exactly(s,'#include "options_menu.h"','#include "options_menu.h"\n#include "pad.h"\nextern bool usm_touch_take_menu(void);')
 s=exactly(s,'    fo_73ea70(c);','    fo_73ea70(c);\n    usm_pad_context_scene(usm_touch_take_menu(),LD8(0x96feb8+0xe1)||LD8(0x96feb8+0xe2));')
 return s
edit('fps60.c',frame_context)
def movie_context(s):
 s=exactly(s,'#include "pcm_ring.h"','#include "pcm_ring.h"\n#include "pad.h"')
 s=exactly(s,'    g_open = 0;','    g_open = 0;\n    usm_pad_context_movie(false);')
 s=exactly(s,'    g_open = 1;','    g_open = 1;\n    usm_pad_context_movie(true);')
 return s
edit('bink.c',movie_context)

# Distinguish true successful game-frame presentation from generated intermediates.
from metrics_overlay import transform_gl,transform_options
edit('gl.c',transform_gl)
edit('options_menu.c',transform_options)

# Optional compact local movie bridge; original Bink path retained for full-size builds.
from compact_movie import transform as transform_compact_movie
edit('bink.c',transform_compact_movie)

# Readable touch targets on small iPhones; preserve original bitmap font.
from mobile_legibility import transform as transform_legibility, prompts as touch_prompts
edit('options_menu.c',transform_legibility)
edit('prompts.c',touch_prompts)

# PC assets have literal PS button tokens; update both lookup and draw paths.
from tutorial_mobile import transform as transform_tutorial_mobile
edit('prompts.c',transform_tutorial_mobile)
from native_menu_pointer import transform as transform_native_menu_pointer
edit('shims_user32.c',transform_native_menu_pointer)

# Review fixes: prevent movie fast-forward in background, bounded natural audio drain, no hard crash on decode failure.
from movie_lifecycle import transform as transform_movie_lifecycle
edit('bink.c',transform_movie_lifecycle)

# Preserve the actual PE headers required by translated startup and report true guest traps on mobile.
from loader_robustness import transform as transform_loader_robustness
edit('android_platform.c',transform_loader_robustness)
from loader_robustness import transform_save
edit('shims_kernel32.c',transform_save)

# The restored asset pack is independent from an optional full-screen color grade.
# Default mobile rendering avoids the extra framebuffer copy/post pass.
def mobile_grade(s):
 s=exactly(s,'/* the swap interval that paces this frame rate by itself, 0 when it does not divide the refresh rate */', '''static bool ios_grade_enabled(void) {
    return options_get_color_grade() && usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;
}
/* the swap interval that paces this frame rate by itself, 0 when it does not divide the refresh rate */''')
 s=exactly(s,'int grade = usm_visual_preset_current()!=USM_VISUAL_ORIGINAL;','int grade = ios_grade_enabled();')
 return exactly(s,'glUniform1i(s_fl[6], usm_visual_preset_current()!=USM_VISUAL_ORIGINAL);','glUniform1i(s_fl[6], ios_grade_enabled());')
edit('gl.c',mobile_grade)

from freeze_diagnostic import platform as diagnostic_platform, renderer as diagnostic_renderer
edit('android_platform.c',diagnostic_platform)
edit('gl.c',diagnostic_renderer)
from texture_first_draw import transform as transform_texture_first_draw
edit('gl.c',transform_texture_first_draw)
from texture_telemetry import transform as transform_texture_telemetry
edit('gl.c',transform_texture_telemetry)

# The touch settings view uses a centred 16:9 logical canvas. Preserve its aspect and hit map
# even when the game itself occupies a wider landscape display.
def mobile_options_viewport(s):
 s=exactly(s,'    glViewport(0, 0, g_screen_w, g_screen_h);  /* the real buffer; the layout below stays in screen_w x screen_h (100% size) */','''    int vw=g_screen_w,vh=g_screen_h;
    if(g_open){if((uint64_t)vw*9>(uint64_t)vh*16)vw=vh*16/9;else vh=vw*9/16;}
    glViewport((g_screen_w-vw)/2,(g_screen_h-vh)/2,vw,vh);''')
 return exactly(s,'static void cleanup_gui_gl_state(void) {','static void cleanup_gui_gl_state(void) {\n    glViewport(0,0,g_screen_w,g_screen_h);')
edit('options_menu.c',mobile_options_viewport)



# Edge delivery only on observed DirectInput state; frame boundary separates rapid presses.
from pad_edge_delivery import transform as pad_edge_transform, frame as pad_edge_frame
edit('input.c',pad_edge_transform)
edit('fps60.c',pad_edge_frame)

# R6: renderer ownership and shader/resource failure safety, then observable replacements.
from shader_lifecycle import transform as transform_shader_lifecycle
edit('gl.c',transform_shader_lifecycle)
from asset_trace import transform as transform_asset_trace
edit('gl.c',transform_asset_trace)

# R6: recoverable writes, bounded I/O errors, save path casing and validated settings.
import progression_safety as ps
edit('shims_kernel32.c',ps.kernel32)
edit('shims_misc.c',ps.misc)
edit('options_menu.c',ps.options)
edit('bink.c',ps.movie)
import mobile_graphics_settings as mg
edit('options_menu.c',mg.options)
edit('options_menu.h',mg.header)
import save_path_language as spl
edit('util.c',spl.paths)
edit('shims_misc.c',spl.language)

# Authenticated local menu instrumentation, off in normal builds; no profile text logging.
from menu_trace import transform as transform_menu_trace
edit('hud_fix.c',transform_menu_trace)
from menu_draw_trace import transform as transform_menu_draw_trace
edit('hud_fix.c',transform_menu_draw_trace)

# R6: native original menu + keyboard, never a replacement profile or launcher.
from title_mobile import transform as transform_title_mobile,transform_user32 as transform_title_cursor
edit('hud_fix.c',transform_title_mobile)
edit('shims_user32.c',transform_title_cursor)
from profile_mobile import transform as transform_profile_mobile,transform_user32 as transform_profile_cursor
edit('hud_fix.c',transform_profile_mobile)
edit('shims_user32.c',transform_profile_cursor)

# Lossless removal of redundant driver state updates; original draws, geometry and timing remain.
from combat_state_cache import transform as transform_combat_cache,active_samplers
edit('gl.c',transform_combat_cache)
edit('gl.c',active_samplers)

# Preserve exact PCM/cursor behavior while removing muted voice sample reads and locked diagnostic I/O.
from audio_stream_perf import sound as audio_stream_perf
edit('sound.c',audio_stream_perf)

# Internal command encoding: keep exact GPU draw and dirty-state semantics with smaller packets.
from combat_command_wire import transform as transform_compact_draw,batch_state
edit('gl.c',transform_compact_draw)
edit('gl.c',batch_state)

from audio_stream_perf import filesystem as filesystem_cache
edit('util.c',filesystem_cache)

# Original Win32 options widgets and save-slot menu events keep the guest authority.
from options_native import transform as transform_options_native,transform_user32 as transform_options_pointer
edit('hud_fix.c',transform_options_native)
edit('shims_user32.c',transform_options_pointer)
from load_mobile import transform as transform_load_mobile,transform_user32 as transform_load_pointer
edit('hud_fix.c',transform_load_mobile)
edit('shims_user32.c',transform_load_pointer)

from texmod_rgba_fast import transform as transform_rgba_fast
edit('texmod.c',transform_rgba_fast)

# Prompt cache mutex declaration must be explicit on both Apple and Linux SDKs.
edit("prompts.c",lambda s:exactly(s,"#include <string.h>","#include <string.h>\n#include <pthread.h>"))

# The original title/profile/front-end loop can draw without the world frame hook.
from menu_context_frontend import transform as transform_frontend_context
edit('hud_fix.c',transform_frontend_context)

from options_layout import transform as transform_options_layout
edit('hud_fix.c',transform_options_layout)
edit('hud_fix.c',lambda s:exactly(s,'if(!pcopt_active(mgr)||!title_mem(c->esp,40)||!title_mem(c->esi,0x54)||LD32(c->esi+0x1c)!=mgr)return;','if(!pcopt_active(mgr)||!title_mem(c->esp,40)||!title_mem(c->esi,0x54)||LD32(c->esi+0x1c)!=mgr)return;\n usm_touch_mark_native_menu();'))

# Direct native movie BGRA only on exact successful movie buffer token and verified GL capability.
import movie_bgra
edit('gl.c',movie_bgra.gl)
edit('bink.c',movie_bgra.bink)

# These exact prelinked source pairs come from the owner's actual private runtime trace.
from shader_source_warmup import transform as transform_shader_source_warmup
edit('gl.c',transform_shader_source_warmup)

# Original single-OK tutorial popup: larger projection and native original handler.
from tutorial_layout import transform as transform_tutorial_layout,transform_user32 as transform_tutorial_pointer
edit('hud_fix.c',transform_tutorial_layout)
edit('shims_user32.c',transform_tutorial_pointer)

from direct_menu_overlay import transform as transform_direct_menu_overlay
edit('hud_fix.c',transform_direct_menu_overlay)

# Verified original hero/boss gauge panels: grouped proportional scale, capped to safe HUD region.
from health_widget_reflow import transform as transform_health_widgets
edit('hud_fix.c',transform_health_widgets)

# Original frontend typography, profile editor and named white artwork.
from frontend_mobile_polish import transform as transform_frontend_polish
edit('hud_fix.c',transform_frontend_polish)

# Native mobile settings use privately supplied original glyph metrics and centered touch layout.
from native_settings_polish import transform as transform_native_settings_polish
edit('options_menu.c',transform_native_settings_polish)
# Original pause menu: proportional touch grid, native selection and original glyphs.
from pause_mobile import transform as transform_pause_mobile, transform_user32 as transform_pause_pointer
edit('hud_fix.c',transform_pause_mobile)
edit('shims_user32.c',transform_pause_pointer)

# R7: exact guarded escape meter and relative camera sampled by original consumer.
from r7_gesture import input as r7_camera_input,hud as r7_escape_hud
edit('input.c',r7_camera_input)
from r7_gesture import camera_stability
edit('input.c',camera_stability)
edit('hud_fix.c',r7_escape_hud)
# R8: one coherent scene target, with only explicit user-selected resolution.
# Retain the original sampler on verified single-level restored font atlases.
from font_single_level import transform as preserve_font_single_level
edit('gl.c',preserve_font_single_level)

# Verified original loading actor, named background, front-end and mini panel.
import mobile_r8
edit('hud_fix.c',mobile_r8.hud)
edit('fps60.c',mobile_r8.fps)

# Stable HD startup profile and monotone, opt-in interpolation only.
import quality_stability
edit('options_menu.c',quality_stability.options)
edit('gl.c',quality_stability.gl)
edit('input.c',mobile_r8.input_keyboard)

# Verified original animated pre-main title/loading composite and scenery paths.
from loading_title_exact import transform as transform_loading_title_exact
edit('hud_fix.c',transform_loading_title_exact)

# Lossless layout memoization and compact internal state spans.
from r8_perf_exact import transform as transform_perf_exact
edit('gl.c',transform_perf_exact)

# Verified original mini-panel nested visible quad list (live host reconstruction).
from mini_exact import transform as transform_mini_exact
edit('hud_fix.c',transform_mini_exact)

# Correct effective stencil world classification and preserve ordered fog state.
from sky_stability import transform as transform_sky_stability
edit('gl.c',transform_sky_stability)

# Verified visible mini tutorial text, exact normalized rendered aliases only.
import qte_live
edit('hud_fix.c',qte_live.transform_hud)
edit('prompts.c',qte_live.transform_prompts)

# Preserve original single-level RGBA sampling, not just the two font atlases.
from preserve_single_mips import transform as transform_all_single_mips
edit('gl.c',transform_all_single_mips)

# Optional, bounded owner-derived HD city signs; existing three presets unchanged.
import apply_hd_signs as hd_signs
edit('options_menu.c',hd_signs.options)
edit('texmod.h',hd_signs.tex_h)
edit('texmod.c',hd_signs.tex_c)
edit('d3d9.h',hd_signs.d3d_h)
edit('gl.c',hd_signs.gl_c)

# Exact original post-tutorial camera-panel projection transitions, live replay verified.
import panel_follow_modernization as panel_interactive
edit('hud_fix.c',panel_interactive.hud)
edit('d3d9_null.c',panel_interactive.d3d)

# Verified original hero controller state; visual emphasis only, no input changes.
import actual_motion
edit('fps60.c',actual_motion.fps)

# Original named-config Free Roam in a distinct fresh per-session sandbox.
import freeroam_mode_integration as free_roam
edit('android_platform.c',free_roam.platform)
edit('shims_misc.c',free_roam.registry)
edit('gl.c',free_roam.gl)
edit('options_menu.c',free_roam.options)
edit('shims_user32.c',free_roam.user32)
edit('hud_fix.c',free_roam.hud_mode)
edit('shims_kernel32.c',free_roam.kernel_guard)
edit('hud_fix.c',free_roam.readiness)
edit('shims_kernel32.c',free_roam.kernel_readiness)

# Verified original pause actor scope and bounded completed Resume touch.
from pause_mobile_r8_recovery import transform_hud as pause_r8
edit('hud_fix.c',pause_r8)

# Verified native fresh Free Roam profile default, unknown/custom fallback manual.
import auto_integration
edit('hud_fix.c',auto_integration.hud)
edit('shims_user32.c',auto_integration.user32)
edit('android_platform.c',auto_integration.friendly_exit)

# Exact live-audited uniform-bank revision cache. No diagnostic overhead in production.
from uniform_epoch import transform as transform_uniform_epoch
edit('gl.c',transform_uniform_epoch)

# Optional real tested world-only City Lights/Neon NY, no extra pass or texture fetch.
import city_neon_vivid
edit('gl.c',city_neon_vivid.gl)
edit('d3d_cg.c',city_neon_vivid.cg)
edit('options_menu.c',city_neon_vivid.options)

# Optional adaptive Free Roam crowd, original default remains unchanged.
import subprocess,tempfile
with tempfile.TemporaryDirectory(prefix='usm-crowd-') as crowd_dir:
    subprocess.run([sys.executable,str(Path(__file__).with_name('adapt_crowd.py')),str(dst),crowd_dir],check=True)
    for f in ('native.c','gl.c','options_menu.c'):
        shutil.copy2(Path(crowd_dir)/f,dst/f)

# Optional signed local content update overlay, disabled in the absence of a
# provisioned release public key. No update endpoint/credentials baked in.
subprocess.run([sys.executable,str(base/'simulator-smoke/update-native/merge_r8.py'),str(base)],check=True)

# R9: exact mobile camera, native menu route and contextual HUD. Source only.
r9dir=Path(__file__).resolve().parent
from r9_hud import transform as r9_hud
from menu_crisp import gl as r9_crisp_gl, options as r9_crisp_options, controls as r9_crisp_controls, hud as r9_crisp_hud, pause_footer as r9_crisp_pause, user32 as r9_crisp_user32, input_poll as r9_crisp_input
for patchname in ('r9-camera.patch','framing.patch'):
    subprocess.run(['patch','-p1','-d',str(dst),'-i',str(r9dir/patchname)],check=True)
edit('hud_fix.c',r9_hud)
edit('hud_fix.c',lambda s:exactly(s,'static float g_radar_yoff;', '''#ifdef USM_UPDATE_ENABLED
#include "layout_profile.h"
#endif
static float usm_layout_radar_center(void){
#ifdef USM_UPDATE_ENABLED
 const USMLayoutProfile*p=usm_patch_layout();if(p&&usm_layout_profile_valid(p))return p->radar_center;
#endif
 return 92.f;
}
static float g_radar_yoff;''').replace('g_radar_yoff=UnY(&h,92.f)-cy;','g_radar_yoff=UnY(&h,usm_layout_radar_center())-cy;'))
edit('gl.c',r9_crisp_gl)
edit('options_menu.c',lambda s:r9_crisp_controls(r9_crisp_options(s)))
edit('hud_fix.c',r9_crisp_hud)
edit('shims_user32.c',r9_crisp_user32)
edit('input.c',r9_crisp_input)
subprocess.run([sys.executable,str(r9dir/'r9-update/apply_platform.py'),'ios',str(dst),str(base/'port-input'),str(base/'port-runtime/update-native')],check=True)

# R10 development: interpreter-based gameplay modules, private signature-verified source only.
def logic_input(s):
 s='#include "logic_bridge.h"\n'+s
 a='    int lx=options_menu_is_open()?0:edge.lx,ly=options_menu_is_open()?0:edge.ly;'
 s=exactly(s,a,'    if(!options_menu_is_open()&&usm_pad_context_mode()==USM_TOUCH_WORLD){\n        int px=rx,py=ry;\n        if(usm_logic_live_camera(edge.rx,edge.ry,options_get_cam_invert_x(),options_get_cam_invert_y(),(int)lroundf(sens*1000.f),&px,&py)){rx=px;ry=py;}\n    }\n    int lx=options_menu_is_open()?0:edge.lx,ly=options_menu_is_open()?0:edge.ly;')
 return exactly(s,'    movement_axes(&lx,&ly);', '    movement_axes(&lx,&ly);\n    if(!options_menu_is_open()&&usm_pad_context_mode()==USM_TOUCH_WORLD){int px=lx,py=ly;if(usm_logic_live_movement(edge.lx,edge.ly,lx,ly,&px,&py)){lx=px;ly=py;}}\n')
edit('input.c',logic_input)

# Scripted crowd budget cannot exceed the real native, pressure-tested density budget.
def logic_crowd(s):
 s='#include "logic_bridge.h"\n'+s
 a='    if (LDF32(0x937ff8) > cap) STF32(0x937ff8, cap);'
 return exactly(s,a,'    float limited=LDF32(a);if(isfinite(limited)&&limited>=0.f&&limited<=1.f&&isfinite(cap)&&cap>=0.f&&cap<=1.f&&pool>=10&&pool<=12){\n      int adjusted=0;if(usm_logic_live_crowd((int)lroundf(limited*1000.f),(int)lroundf(cap*1000.f),pool,pool==12&&options_crowd_busy()&&usm_crowd_headroom(),&adjusted))STF32(a,fminf(limited,adjusted*.001f));\n    }\n    if (LDF32(0x937ff8) > cap) STF32(0x937ff8, cap);')
edit('native.c',logic_crowd)

# Content was authenticated/prepared by the iOS coordinator before game threads.
content_input=dst/'android_platform.c';content_output=dst/'android_platform.content.tmp'
subprocess.run([sys.executable,str(r9dir/'integrate_content.py'),'--prestart',str(content_input),str(content_output)],check=True)
content_output.replace(content_input)
# Signed new exact resource claims are resolved before fallback to save/modpack files.
for name in ('util.c','shims_kernel32.c'):
 native_input=dst/name;native_output=dst/(name+'.content.tmp')
 subprocess.run([sys.executable,str(r9dir/'integrate_namespace.py'),str(native_input),str(native_output)],check=True)
 native_output.replace(native_input)

# Dynamic signed ambience: only in the existing positively classified 3D world fog path.
def logic_grade(s):
 s='#include "logic_bridge.h"\n'+s
 return exactly(s,'    cached=n-warm;', '    cached=n-warm;cached=usm_logic_live_grade(c,(int)lroundf(cached*1000.f),enabled)*.001f;')
edit('gl.c',logic_grade)

# Native dispatch never uses arbitrary guest/host data; exact main game Ctx only.
edit('android_platform.c',lambda s:exactly(exactly(s,'#include "usm_android.h"','#include "usm_android.h"\n#include "core_startup.h"'),'    Ctx* c = ctx_new(4 * 1024 * 1024);\n    (void)c;', '    Ctx* c = ctx_new(4 * 1024 * 1024);\n    core_pin_game_ctx(c);'))

# Postprocess/framegen source-only signed shader changes, bound to rendering thread.
from integrate_shader import transform_gl as transform_signed_shader
edit('gl.c',transform_signed_shader)

# Authenticated exact original movie resources; stable staged playback leases.
from integrate_movie_bink import transform as transform_signed_movie
edit('bink.c',transform_signed_movie)

# Signed native menu design is applied after original layout and camera changes.
from integrate_ui_design import options as transform_signed_ui
edit('options_menu.c',transform_signed_ui)

# Signed Settings-only page graph, no graph means unchanged ID14/native menu.
from integrate_ui_graph import options as transform_signed_graph
edit('options_menu.c',transform_signed_graph)
