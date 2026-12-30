"""Compile exact old/new mixer and actual ring; synthetic PCM fixtures only."""
from pathlib import Path
import os,shlex,subprocess,tempfile
p=Path(__file__).resolve().parents[1]
cc=shlex.split(os.environ.get("CC","cc"))
s=(p/'upstream/src/android/sound.c').read_text(); new=(p/'ios-runtime-draft/sound.c').read_text()
struct=s[s.index('#define RATE'):s.index('static Buf* buf')]
frame=s[s.index('static uint32_t frame_bytes'):s.index('static void gains')]
def excerpt(t,name):
 i=t.index('        memset(acc, 0, sizeof acc);'); j=t.index('        int w = usm_audio_write' if '        int w = usm_audio_write' in t else '        aaudio_result_t w = AAudioStream_write',i)
 return 'static void '+name+'(void){float acc[GRAIN*2];\n'+t[i:j]+'}\n'
code=r'''#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <assert.h>
static void vlog(const char*fmt,...){(void)fmt;}
'''+struct+frame+'static int16_t g_aud_mem[GRAIN*2];\n'+excerpt(s,'baseline')+excerpt(new,'patched')+r'''
static uint32_t rng=27; static uint32_t random_value(void){rng=rng*1664525u+1013904223u;return rng;}
int main(void){
 int16_t samples[8192],first[GRAIN*2];for(unsigned i=0;i<8192;i++)samples[i]=(int16_t)random_value();
 for(int k=0;k<2000;k++){
  Buf initial[8],b[8];unsigned waits=random_value()%2049;
  for(int j=0;j<8;j++){uint32_t r=random_value();unsigned frames=64+r%1024;initial[j]=(Buf){.data=(void*)samples,.bits=(r&1)?8:16,.channels=1+(r>>1&1),.freq=8000+r%88000,.pos=r%frames,.playing=1,.looping=r>>2&1,.stream=r>>3&1,.fresh=(int64_t)(r%1024),.gl=(r&32)?0.f:0.87f,.gr=(r&16)?0.f:0.37f};initial[j].bytes=frames*frame_bytes(initial+j);g_bufs[j]=b+j;}
  memcpy(b,initial,sizeof b);g_waits=waits;baseline();memcpy(first,g_aud_mem,sizeof first);Buf result[8];memcpy(result,b,sizeof b);unsigned end_waits=g_waits;
  memcpy(b,initial,sizeof b);g_waits=waits;patched();assert(!memcmp(first,g_aud_mem,sizeof first));assert(g_waits==end_waits);for(int j=0;j<8;j++)assert(b[j].pos==result[j].pos&&b[j].playing==result[j].playing&&b[j].fresh==result[j].fresh);
 }
 memset(g_bufs,0,sizeof g_bufs);Buf edge={.data=(void*)samples,.bytes=2,.freq=1000000,.channels=1,.bits=16,.pos=0,.playing=1,.looping=1,.gl=1,.gr=1};g_bufs[0]=&edge;patched();assert(edge.pos>=0&&edge.pos<1);edge.bytes=0;patched();assert(!edge.playing);edge.bytes=2;edge.pos=1e20;edge.playing=1;patched();assert(edge.pos>=0&&edge.pos<1);puts("2000 baseline/new bit-exact PCM+cursor+stream grain cases, oversized loop/empty/out-of-range guards PASS");}
'''
with tempfile.TemporaryDirectory() as d:
 d=Path(d);(d/'test.c').write_text(code)
 # An optimizer may fuse multiply/add in one mixer but not the other after
 # the muted-channel fast path changes loop shape. Compare the exact PCM
 # output under one explicit rounding contract, also used to build sound.c.
 flags=['-O2','-ffp-contract=off','-Wall','-Wextra','-Wno-unused-variable','-pthread']
 def run_mixer(extra):
  subprocess.run([*cc,*flags,*extra,str(d/'test.c'),'-lm','-o',str(d/'test')],check=True)
  subprocess.run([str(d/'test')],check=True)
 run_mixer([])
 # Probe compiler support, not test success: if native compilation is
 # supported its real byte-exact regression must pass too.
 probe=subprocess.run([*cc,'-march=native','-x','c','-c','-o',str(d/'probe.o'),'-'],input=b'int native_probe(void){return 0;}\n',stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
 if probe.returncode==0:
  print('Native CPU PCM rounding contract (-march=native, -ffp-contract=off)',flush=True)
  run_mixer(['-march=native'])
 else:
  print('Native CPU variant unavailable: '+probe.stdout.decode(errors='replace').strip(),flush=True)
 (d/'pcm_ring.h').write_text((p/'port-runtime/audio/pcm_ring.h').read_text());(d/'pcm_ring.c').write_text((p/'port-runtime/audio/pcm_ring.c').read_text())
 (d/'ring.c').write_text(r'''#include <assert.h>
#include <string.h>
#include <stdio.h>
#include "pcm_ring.h"
int main(void){USMPcmRing r;assert(!usm_pcm_init(&r));usm_pcm_set_active(&r,true);int16_t a[USM_GRAIN*2],b[USM_GRAIN*2];for(int i=0;i<2000;i++){for(int j=0;j<USM_GRAIN*2;j++)a[j]=(int16_t)(i+j);assert(usm_pcm_write(&r,a,0));assert(usm_pcm_read(&r,b));assert(!memcmp(a,b,sizeof a));assert(!usm_pcm_read(&r,b));for(int j=0;j<USM_GRAIN*2;j++)assert(!b[j]);}usm_pcm_set_active(&r,false);assert(!usm_pcm_read(&r,b));usm_pcm_close(&r);usm_pcm_destroy(&r);puts("2000 PCM ring full overwrites, underflow silence, inactive/closed PASS");}''')
 subprocess.run([*cc,'-O2','-pthread',str(d/'ring.c'),str(d/'pcm_ring.c'),'-o',str(d/'ring')],check=True);subprocess.run([str(d/'ring')],check=True)
