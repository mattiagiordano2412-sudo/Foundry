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

print('Draft transform finished; Apple compilation and actual linked game remain necessary. android_platform.c must be replaced before build.')
# Actual PE loading/import binding and Windows API shims stay the upstream implementation; remove the Java shell.
def platform(s):
 for inc in ('#include <jni.h>','#include <android/log.h>','#include <android/native_window_jni.h>'):
  s=exactly(s,inc,'')
 s=exactly(s,'#include <android/native_window.h>','#include <android/native_window.h>\n#include "ios_platform_api.h"\n#include "pad.h"\n#include <CommonCrypto/CommonDigest.h>')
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
 i=s.index('/* NativeBridge.start(');s=s[:i]+'''bool usm_ios_game_start(const char*g,const char*s,int w,int h){if(!g||!s||g[0]!='/'||s[0]!='/'||strlen(g)>=sizeof g_game_dir||strlen(s)>=sizeof g_save_dir||w<160||h<90||w>4096||h>4096)return false;bool expected=false;if(!atomic_compare_exchange_strong(&g_started,&expected,true))return false;
 snprintf(g_game_dir,sizeof g_game_dir,"%s",g);snprintf(g_save_dir,sizeof g_save_dir,"%s",s);g_screen_w=w;g_screen_h=h;g_window.width=w;g_window.height=h;
 pthread_attr_t attr;pthread_attr_init(&attr);pthread_attr_setstacksize(&attr,1024*1024);pthread_attr_setdetachstate(&attr,PTHREAD_CREATE_DETACHED);pthread_t t;int e=pthread_create(&t,&attr,boot_thread,NULL);pthread_attr_destroy(&attr);if(e){atomic_store(&g_started,false);return false;}return true;}
'''
 return s
edit('android_platform.c',platform)
print('Native loader draft generated; exact SHA checked before guest PE mapping; no JNI remains.')
