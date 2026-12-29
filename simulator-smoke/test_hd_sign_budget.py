from pathlib import Path
import subprocess,tempfile
O=Path(__file__).resolve().parent
s=(O.parent/'ios-runtime-draft/gl.c').read_text()
probe=s[s.index('static void texmod_probe('):s.index('static void upload_mip(',s.index('static void texmod_probe('))]
free=s[s.index('static void free_(Res* r)'):s.index('/* ---- the game thread',s.index('static void free_(Res* r)'))]
# Verify exact stock FIFO order used in actual draw path.
stock='''if (r && !r->sent && !r->cube && r->bits[0] && !(r->usage & 1))
            upload_level(r, 0);
        if (r && !r->tmstate && g_tm_on) texmod_probe(r);'''
assert stock in s
stub=r'''
#include "hd_sign_budget.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <pthread.h>
#include <stdlib.h>
typedef struct {uint32_t tmstate,tmidx,tm_hd_bytes,usage,cube,sent,dropped,base,w,h,fmt,fbo,rb,gl,size,gl_bytes,uploaded,tp[5];void*bits[16];} Res;
typedef struct {Res*r;uint32_t level,pad;} CmdUpload;
static _Atomic uint32_t g_hd_sign_reserved=0;
static uint64_t g_tex_live, available;
static int g_tm_on=1, g_fb=0, push_count=0, world=1;
static uint32_t cur_hash=0xd90975e9u;
static CmdUpload cmd;
#define C_UPLOAD 1
#define GL_FRAMEBUFFER 2
static void*push(int op,unsigned n){assert(op==C_UPLOAD&&n==sizeof(CmdUpload));push_count++;return &cmd;}
static void vlog(const char*f,...){(void)f;}
static void texmod_init_roots3(const char*a,const char*b,const char*c){(void)a;(void)b;(void)c;}
static const char*usm_visual_common_dir(void){return NULL;}
static const char*usm_visual_skin_dir(void){return NULL;}
static const char*usm_visual_world_dir(void){return NULL;}
static int texmod_active(void){return 1;}
static uint32_t pitch_of(uint32_t f,uint32_t w){(void)f;return w*4;}
static uint32_t rows_of(uint32_t f,uint32_t h){(void)f;return h;}
static uint32_t texmod_hash(void*b,uint32_t f,uint32_t w,uint32_t h,uint32_t a){(void)b;(void)f;(void)w;(void)h;(void)a;return cur_hash;}
static int texmod_dumping(void){return 0;}
static void texmod_dump(uint32_t h,uint32_t f,uint32_t w,uint32_t y,void*b,uint32_t a){(void)h;(void)f;(void)w;(void)y;(void)b;(void)a;}
static int texmod_find(uint32_t h){(void)h;return 3;}
static uint32_t texmod_world_bytes(int i){assert(i==3);return world?usm_hd_sign_descriptor(cur_hash)->bytes:0;}
static uint64_t os_proc_available_memory(void){return available;}
static void glBindFramebuffer(int a,int b){(void)a;(void)b;}
static void glDeleteFramebuffers(int n,const uint32_t*b){(void)n;(void)b;}
static void glDeleteRenderbuffers(int n,const uint32_t*b){(void)n;(void)b;}
static void glDeleteTextures(int n,const uint32_t*b){(void)n;(void)b;}
static void glDeleteBuffers(int n,const uint32_t*b){(void)n;(void)b;}
'''
main=r'''
static void *concur(void*x){
 unsigned count=0;
 for(unsigned i=0;i<1000;i++){
   if(usm_hd_sign_reserve(&g_hd_sign_reserved,699008,256u<<20)){count++;assert(atomic_load(&g_hd_sign_reserved)<=USM_HD_SIGN_BUDGET);assert(usm_hd_sign_release(&g_hd_sign_reserved,699008));}
 }
 return (void*)(uintptr_t)count;
}
int main(){
 uint8_t sample[4]={0};Res r={.w=1,.h=1,.bits={sample},.sent=1};
 available=256u<<20;texmod_probe(&r);assert(r.tmstate==2&&r.tm_hd_bytes==174752&&atomic_load(&g_hd_sign_reserved)==174752&&cmd.r==&r&&push_count==1);
 free_(&r);assert(!r.tm_hd_bytes&&!atomic_load(&g_hd_sign_reserved));free_(&r);assert(!atomic_load(&g_hd_sign_reserved));
 r.tmstate=0;available=64u<<20;texmod_probe(&r);assert(r.tmstate==1&&!r.tm_hd_bytes&&push_count==1);
 r.tmstate=0;available=0;texmod_probe(&r);assert(r.tmstate==1&&!r.tm_hd_bytes&&push_count==1);
 r.tmstate=0;available=256u<<20;atomic_store(&g_hd_sign_reserved,USM_HD_SIGN_BUDGET);texmod_probe(&r);assert(r.tmstate==1&&!r.tm_hd_bytes&&push_count==1);
 r.tmstate=0;world=0;texmod_probe(&r);assert(r.tmstate==2&&!r.tm_hd_bytes&&push_count==2);
 atomic_store(&g_hd_sign_reserved,0);assert(!usm_hd_sign_release(&g_hd_sign_reserved,1));assert(!usm_hd_sign_reserve(&g_hd_sign_reserved,USM_HD_SIGN_BUDGET+1,256u<<20));
 pthread_t threads[16];for(unsigned i=0;i<16;i++)assert(!pthread_create(&threads[i],NULL,concur,NULL));
 unsigned success=0;for(unsigned i=0;i<16;i++){void*p;assert(!pthread_join(threads[i],&p));success+=(unsigned)(uintptr_t)p;}
 assert(atomic_load(&g_hd_sign_reserved)==0);assert(success>0);
 printf("PASS FIFO admission/fallback/release, original UI unbudgeted, %u concurrent reservations/release; live cap 12MiB\n",success);
}
'''
with tempfile.TemporaryDirectory() as td:
 t=Path(td);c=t/'test_budget.c';c.write_text(stub+probe+free+main)
 subprocess.run(['cc','-O2','-Wall','-Werror','-pthread','-I'+str(O.parent/'port-runtime/mods'),str(c),'-o',str(t/'test-budget')],check=True)
 subprocess.run([str(t/'test-budget')],check=True)
