"""Compile snippets from exact deterministic transformed runtime; fixture files only.
This exercises host POSIX saves, async worker and directory search (not a guest game or iPhone)."""
from pathlib import Path
import ast,sys,subprocess,tempfile,os
root=Path(__file__).parent
if os.environ.get('USM_GENERATED_RUNTIME'):
    up=Path(os.environ['USM_GENERATED_RUNTIME'])
    k,m,o,b=[(up/f).read_text() for f in ('shims_kernel32.c','shims_misc.c','options_menu.c','bink.c')]
else:
    import progression_safety as p
    up=root/'upstream'
    sys.path.insert(0,str(up))
    import loader_robustness,mobile_menu,metrics_overlay,mobile_legibility,compact_movie,movie_lifecycle
    ad=ast.parse((up/'adapt.py').read_text()); ns={}
    for node in ad.body:
     if isinstance(node,ast.FunctionDef) and node.name in ('exactly','quality_defaults','mobile_options_viewport','bink'):
      exec(compile(ast.Module(body=[node],type_ignores=[]),'adapt_subset','exec'),ns)
    k=p.kernel32(loader_robustness.transform_save((up/'shims_kernel32.c').read_text()))
    m=p.misc((up/'shims_misc.c').read_text())
    o=(up/'options_menu.c').read_text()
    for transform in (ns['quality_defaults'],mobile_menu.transform,metrics_overlay.transform_options,mobile_legibility.transform,ns['mobile_options_viewport'],p.options):o=transform(o)
    b=ns['bink']((up/'bink.c').read_text()); b=b.replace('#include "pcm_ring.h"','#include "pcm_ring.h"\n#include "pad.h"').replace('    g_open = 0;','    g_open = 0;\n    usm_pad_context_movie(false);').replace('    g_open = 1;','    g_open = 1;\n    usm_pad_context_movie(true);')
    b=p.movie(movie_lifecycle.transform(compact_movie.transform(b)))
assert 'registry: save failed; prior file kept' in m and 'Save failed; previous settings kept' in o
assert o.index('reg_flush();',o.index('Quit Game confirmed'))<o.index('svcExitProcess();',o.index('Quit Game confirmed'))
assert 'movie: cannot start decoder thread' in b and 'if(pthread_create(&g_mthread,NULL,movie_main,NULL)!=0)' in b
assert k.index('ST32(r->ov,status);')<k.index('pthread_mutex_unlock(&g_io_busy);',k.index('ST32(r->ov,status);'))
print('R5 exact adaptation anchors PASS (four files)')

worker=k[k.index('static void* io_main('):k.index('/* requests of handle')]
startup=k[k.index('static int io_start('):k.index('static void file_ex(')]
find=k[k.index('typedef struct { DIR* d;'):k.index('static void find_first(')]
helper=m[m.index('static int config_commit('):m.index('static void reg_save(void) {',m.index('static int config_commit('))]
head=r'''
#ifdef __APPLE__
#define _DARWIN_C_SOURCE 1
#endif
#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <dirent.h>
#include <sys/stat.h>
#include <pthread.h>
#include <ctype.h>
#include <stdatomic.h>
#include <time.h>
#include <inttypes.h>
#include <stdarg.h>
static void vlog(const char*fmt,...){(void)fmt;}
static unsigned char guest[4096];
static void* H(uint32_t a){assert(a<sizeof guest);return guest+a;}
static uint32_t LD32(uint32_t a){uint32_t x;memcpy(&x,H(a),4);return x;}
static void ST32(uint32_t a,uint32_t x){memcpy(H(a),&x,4);}
typedef struct{uint32_t fn,err,bytes,ov;}Apc;
typedef struct{Apc last;_Atomic unsigned n;}ApcQueue;
typedef struct IoReq{struct IoReq*next;ApcQueue*to;uint32_t h,buf,n,ov,fn;int fd,write_;}IoReq;
static IoReq *g_io_head,*g_io_tail;
static pthread_mutex_t g_io_m=PTHREAD_MUTEX_INITIALIZER,g_io_busy=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_io_cv=PTHREAD_COND_INITIALIZER;static unsigned g_io_depth;
static void apc_push(ApcQueue*q,Apc a){q->last=a;atomic_fetch_add_explicit(&q->n,1,memory_order_release);}
static int create_fail=1;
static int fixture_create(pthread_t*t,const pthread_attr_t*a,void*(*f)(void*),void*p){if(create_fail){create_fail=0;return EAGAIN;}return pthread_create(t,a,f,p);}
#define pthread_create fixture_create
'''
main=r'''
#undef pthread_create
static int sync_fail;
static int fixture_fsync(int fd){if(sync_fail){errno=ENOSPC;return -1;}return fsync(fd);}
#define fsync fixture_fsync
'''
tail=r'''
#undef fsync
static void bytes(const char*p,const char*s){FILE*f=fopen(p,"rb");assert(f);char b[128]={0};size_t n=fread(b,1,sizeof b,f);assert(n==strlen(s)&&!memcmp(b,s,n));fclose(f);}
static void writebytes(const char*p,const char*s){FILE*f=fopen(p,"wb");assert(f);assert(fputs(s,f)>=0);assert(!fclose(f));}
static void wait_apc(ApcQueue*q,unsigned n){struct timespec t={0,1000000};for(unsigned k=0;k<2000&&atomic_load_explicit(&q->n,memory_order_acquire)<n;k++)nanosleep(&t,NULL);assert(atomic_load(&q->n)==n);}
static void queue(ApcQueue*q,int fd,int write_,unsigned n){IoReq*r=calloc(1,sizeof *r);assert(r);*r=(IoReq){NULL,q,12,512,n,64,1,fd,write_};ST32(64,0x103);ST32(68,0);ST32(72,0);pthread_mutex_lock(&g_io_m);assert(!g_io_head);g_io_head=g_io_tail=r;g_io_depth++;pthread_cond_signal(&g_io_cv);pthread_mutex_unlock(&g_io_m);}
int main(void){
 char tmp[]="/tmp/usm-progression-fixtures-XXXXXX";assert(mkdtemp(tmp));char old[256],next[256],dirpath[256],valid[256],bad[256];snprintf(old,sizeof old,"%s/settings.ini",tmp);snprintf(next,sizeof next,"%s/settings.tmp",tmp);writebytes(old,"previous");
 FILE*f=fopen(next,"wb");assert(f);fputs("complete",f);assert(config_commit(f,next,old));bytes(old,"complete");assert(access(next,F_OK)!=0);
 f=fopen(next,"wb");assert(f);fputs("new",f);sync_fail=1;assert(!config_commit(f,next,old));bytes(old,"complete");assert(access(next,F_OK)!=0);sync_fail=0;
 snprintf(dirpath,sizeof dirpath,"%s/existing-directory",tmp);assert(!mkdir(dirpath,0700));f=fopen(next,"wb");assert(f);fputs("new",f);assert(!config_commit(f,next,dirpath));bytes(old,"complete");assert(access(next,F_OK)!=0);
 snprintf(valid,sizeof valid,"%s/Save0",tmp);snprintf(bad,sizeof bad,"%s/Save1",tmp);writebytes(valid,"slot");assert(!symlink("/no-such-usm-path",bad));
 Find d={0};d.d=opendir(tmp);assert(d.d);strcpy(d.pat,"Save?");strcpy(d.dir,tmp);assert(find_next(&d,128));assert(!strcmp((char*)H(128+44),"Save0"));assert(LD32(128+32)==4);assert(!find_next(&d,128));closedir(d.d);
 assert(io_start()==0);assert(io_start()==1);assert(io_start()==1);
 ApcQueue q={0};int fd=open(valid,O_RDONLY);assert(fd>=0);queue(&q,fd,0,4);wait_apc(&q,1);pthread_mutex_lock(&g_io_busy);assert(LD32(64)==0&&LD32(68)==4&&!memcmp(H(512),"slot",4));assert(q.last.err==0&&q.last.bytes==4);pthread_mutex_unlock(&g_io_busy);
 queue(&q,fd,1,4);wait_apc(&q,2);pthread_mutex_lock(&g_io_busy);assert(LD32(64)==0xc0000001u&&LD32(68)==0);assert(q.last.err==29&&q.last.bytes==0);close(fd);pthread_mutex_unlock(&g_io_busy);
 int out=open(valid,O_RDWR);assert(out>=0);memcpy(H(512),"news",4);queue(&q,out,1,4);wait_apc(&q,3);pthread_mutex_lock(&g_io_busy);assert(LD32(64)==0&&LD32(68)==4&&q.last.err==0);close(out);pthread_mutex_unlock(&g_io_busy);bytes(valid,"news");
 unlink(valid);unlink(bad);unlink(old);rmdir(dirpath);rmdir(tmp);puts("POSIX atomic save success+sync failure+rename failure; disappeared save listing; forced worker launch failure+retry; asynchronous success/read-only write failure/write PASS");return 0;
}
'''
with tempfile.TemporaryDirectory(prefix='usm-progression-build-') as td:
 pth=Path(td)/'test.c';pth.write_text(head+worker+startup+main+helper+find+tail)
 out=Path(td)/'run';subprocess.run(['cc','-std=c11','-Wall','-Wextra','-Werror','-pthread',str(pth),'-o',str(out)],check=True);subprocess.run([str(out)],check=True,timeout=10)
