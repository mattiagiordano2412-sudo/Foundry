"""Private source-only merge, exact peer hook anchors. No shared tree edits.
Usage: INPUT_HUD OUTPUT_HUD. This includes original path capture if absent;
network live.c/playout.h and web_path.h must be the matching candidate sources.
"""
from pathlib import Path
import sys
a,b=map(Path,sys.argv[1:]);assert a.resolve()!=b.resolve()
s=a.read_text()
def repl(x,y):
 global s
 assert s.count(x)==1,x;s=s.replace(x,y)
if '#include "web_capture.h"' not in s:
 needle='extern bool livePose(unsigned,uint64_t,uint64_t,const float*,const float (*)[16],float*,float (*)[16],unsigned*);'
 repl(needle,needle+'''
#include "web_capture.h"
extern void live_web_source(const WebPath*);
extern bool live_web_sample(unsigned,uint64_t,const float*,WebPath*);
static bool web_read_guest(void*opaque,uint32_t addr,void*out,size_t n){(void)opaque;if(!title_mem(addr,n))return false;memcpy(out,H(addr),n);return true;}
''')
 needle=' if(!livePose(swing,rig,now,src,local,dst,other,&sample))return;'
 repl(needle,''' WebPath native_web=web_guest_capture(web_read_guest,NULL,swing!=0,src+12);live_web_source(&native_web);
'''+needle+'''
 WebPath remote_web;
 if(live_web_sample(sample,now,dst+12,&remote_web))
  remote_web_submit(c,&remote_web,dst+12,sample,swing!=0);
''')
else:
 # Exact existing candidate path sample diagnostic block.
 old=''' WebPath remote_web;static unsigned actual_web;
 if(live_web_sample(sample,now,dst+12,&remote_web)&&++actual_web<=100){
  vlog("[REMOTEWEB] sample=%u first=%.3f %.3f %.3f last=%.3f %.3f %.3f\\n",sample,(double)remote_web.p[0][0],(double)remote_web.p[0][1],(double)remote_web.p[0][2],(double)remote_web.p[3][0],(double)remote_web.p[3][1],(double)remote_web.p[3][2]);
 }'''
 repl(old,''' WebPath remote_web;
 if(live_web_sample(sample,now,dst+12,&remote_web))
  remote_web_submit(c,&remote_web,dst+12,sample,swing!=0);''')
repl('#include "web_capture.h"','#include "web_capture.h"\n#include "remote_web.h"')
# Production build already has Apple experimental Duo gate; preserve it.
# Diagnostic local mesh probe is optional, not required for native draw.
b.write_text(s)
