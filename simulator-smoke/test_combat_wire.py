"""Compile real renderer packet encode/decode snippets and compare to old state semantics."""
from pathlib import Path
import tempfile,subprocess
root=Path(__file__).resolve().parents[1]
s=(root/'ios-runtime-draft/gl.c').read_text()
beg=s.rindex("typedef struct {",0,s.index("} DrawCmd;"));end=s.index('uint64_t g_dt[5]',beg)
draw=s[beg:end]
p1=s.index('_Static_assert(sizeof(D3DState)<=UINT16_MAX')
p2=s.index("static void patch_state(void)",p1)
producer=s[p1:p2]
r1=s.index("        case C_PATCH: {")
r2=s.index("        case ",r1+14)
state_decoder=s[r1:r2]
# decode case C_DRAW ends immediately before next case (no nested switch).
d1=s.index("        case C_DRAW:",r1);d2=s.index("        case ",d1+14)
draw_decoder=s[d1:d2]
code=r'''
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>
#include "uniform_epoch.h"
/* Layout of the current native D3DState, independently checked by the actual header test. */
typedef union {uint8_t data[43496];struct {uint8_t prefix[4776]; uint8_t vsc[96][16]; uint8_t mid[8872-4776-96*16]; uint8_t psc[8][16]; uint8_t suffix[43496-8872-8*16];};} D3DState;
_Static_assert(sizeof(D3DState)==43496 && offsetof(D3DState,vsc)==4776 && offsetof(D3DState,psc)==8872,"state fixture");
static USMUniformEpoch g_uniform_epoch={1,1};
static D3DState mainstate,g_sent,g_rst;
static const D3DState*g_main=&mainstate;
static int g_gc_state;
enum {C_PATCH=1,C_DRAW=2};
typedef struct {uint32_t size,type;} CmdHead;
static uint8_t bytes[131072];static CmdHead header;
static void*fatal(const char*msg){fprintf(stderr,"%s\n",msg);abort();}
static void*push(unsigned type,unsigned size){header.type=type;header.size=(size+7)&~7u;assert(header.size<=sizeof bytes);return bytes;}
static int usm_patch_raster(uint32_t off,uint32_t len){return len&&off<1024;}
'''+draw+r'''
static DrawCmd decoded;
static void draw_(const DrawCmd*d,uint32_t size){assert(size>=sizeof *d);decoded=*d;}
'''+producer+r'''
static void consume_raw(void){const CmdHead*h=&header;const uint8_t*q=bytes;switch(h->type) {
'''+state_decoder+draw_decoder+r'''
 default:abort();}}
static void consume(void){
 uint64_t vc=g_uniform_epoch.vc,pc=g_uniform_epoch.pc;bool v=false,p=false;
 if(header.type==C_PATCH){
  uint32_t n;memcpy(&n,bytes,4);const uint8_t *q=bytes+4;
  for(unsigned i=0;i<n;i++){
   uint16_t off,len;memcpy(&off,q,2);memcpy(&len,q+2,2);
   for(unsigned j=0;j<len;j++){unsigned k=off+j;v|=(k>=4776 && k<4776+96*16);p|=(k>=8872 && k<8872+8*16);}
   q+=4+len;
  }
 }
 consume_raw();
 assert(g_uniform_epoch.vc==vc+(v&&vc!=UINT64_MAX));
 assert(g_uniform_epoch.pc==pc+(p&&pc!=UINT64_MAX));
}
static unsigned rand32(void){static uint32_t v=1;return v=v*1664525u+1013904223u;}
int main(void){
 memset(&mainstate,0xa5,sizeof mainstate);PatchSpan full={0,sizeof mainstate};send_patches(&full,1);assert(header.size==((8+sizeof mainstate+7)&~7u));consume();assert(!memcmp(&mainstate,&g_rst,sizeof mainstate));
 PatchSpan tail[2]={{sizeof mainstate-1,1},{sizeof mainstate,0}};mainstate.data[sizeof mainstate-1]=0x19;send_patches(tail,2);consume();assert(g_rst.data[sizeof mainstate-1]==0x19);
 for(unsigned k=0;k<10000;k++){
  memset(&mainstate,0,sizeof mainstate);memset(&g_sent,0,sizeof g_sent);memset(&g_rst,0,sizeof g_rst);
  unsigned n=0;PatchSpan sp[128];D3DState expected={0};g_gc_state=1;int dirty=0;
  for(unsigned i=0;i<640;i++)if((rand32()>>24)%10==0){
   if(n==128){send_patches(sp,n);consume();n=0;}
   for(unsigned j=0;j<16;j++)mainstate.data[i*16+j]=expected.data[i*16+j]=(uint8_t)(rand32()>>24);
   sp[n++]=(PatchSpan){i*16,16};if(i*16<1024)dirty=1;
  }
  if(n){send_patches(sp,n);consume();}
  assert(memcmp(&expected,&g_rst,sizeof expected)==0&&memcmp(&expected,&g_sent,sizeof expected)==0);
  assert(g_gc_state==!dirty);
 }
 for(unsigned k=0;k<100000;k++){
  DrawCmd d={0};d.prim=rand32();d.n=rand32();d.base=rand32();d.idx=(int32_t)rand32();d.idx32=rand32()&1;d.nofog=rand32()&1;
  memcpy(push(C_DRAW,DRAW_GPU_BYTES),&d,DRAW_GPU_BYTES);consume();assert(memcmp(&d,&decoded,sizeof d)==0);
 }
 puts("10000 exact state packets, full/last/zero span boundaries, and 100000 compact draw packets match old full state; exact uniform bank epoch independently checked");
 return 0;
}
'''
assert "memcpy(push(C_DRAW,DRAW_GPU_BYTES),d,DRAW_GPU_BYTES);" in s
for guard in ["uint16_t off,len", "if(left<4)", "len>sizeof g_rst-off", "len>left"]:
 assert guard in state_decoder
assert s.count("h->type != C_DRAW || h->size < sizeof(DrawCmd)") == 2
with tempfile.TemporaryDirectory() as td:
 p=Path(td)/"wire.c";p.write_text(code);exe=Path(td)/"wire"
 subprocess.run(["cc","-O2","-std=c11","-Wall","-Wextra","-Wno-unused-function","-I",str(root/"port-runtime/integration"),str(p),"-o",str(exe)],check=True)
 subprocess.run([str(exe)],check=True)
