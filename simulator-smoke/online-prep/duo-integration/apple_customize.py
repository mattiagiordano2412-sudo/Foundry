from pathlib import Path
import os
p=Path('hud.c');s=p.read_text()
needle='static _Atomic uint32_t remote_probe_mesh,remote_probe_palette,remote_probe_n;'
assert s.count(needle)==1
s=s.replace(needle,'''#if defined(__APPLE__) && defined(USM_DUO_EXPERIMENTAL)
/* Runtime f_76e050 overrides the recompiler weak dispatch stub; use its
   genuine fo_76e050 body. f_772810 is renamed only in the private AOT
   copy after exact symbol/relocation validation. */
#define __real_f_76e050 fo_76e050
#define __wrap_f_76e050 f_76e050
#define __real_f_772810 r_772810
#define __wrap_f_772810 f_772810
#endif
'''+needle)
s=s.replace('#if !defined(__APPLE__)','#if !defined(__APPLE__) || defined(USM_DUO_EXPERIMENTAL)')
s=s.replace('#if defined(__APPLE__)\n return false;\n#else\n const char*s=getenv("USM_REMOTE_MESH_TRACE");', '#if defined(__APPLE__)\n extern int duo_role(void);return duo_role()!=0;\n#else\n const char*s=getenv("USM_REMOTE_MESH_TRACE");')
s=s.replace('static bool peer_diag_on(void){const char*s=getenv("USM_REMOTE_PEER_DIAG");return s&&*s==\'1\';}', '''static bool peer_diag_on(void){
#if defined(__APPLE__)
 extern int duo_role(void);return duo_role()!=0;
#else
 const char*s=getenv("USM_REMOTE_PEER_DIAG");return s&&*s=='1';
#endif
}''')
p.write_text(s)
p=Path('USMApp.m');s=Path(os.environ['USM_DUO_APP']).read_text()
s=s.replace('#include <math.h>','#include <math.h>\n#include "pad.h"\n#import "USMDuoLobby.h"\n#include "duo_config.h"\n#include <time.h>')
needle='@property(nonatomic,strong) USMGLView *surface;'
s=s.replace(needle,needle+'\n@property(nonatomic,strong) NSTimer *duoTimer;')
needle=' [super viewDidLoad];self.view.backgroundColor=UIColor.blackColor;activeController=self;'
assert needle in s
s=s.replace(needle,needle+'''
 // Native configuration is requested by an exact original title Host/Join
 // touch, never automatically opened while playing or on loading screens.
 __weak USMController *weakController=self;
 self.duoTimer=[NSTimer scheduledTimerWithTimeInterval:.10 repeats:YES block:^(NSTimer*t){
   USMController*c=weakController;if(!c){[t invalidate];return;}
   if(!c.playing||!usm_pad_native_pointer_enabled())return;
   USMDuoLobbyPump(c,^(NSUInteger role){
     // The player explicitly confirmed Host/Join in the native form. Route one
     // bounded original title tap; failure leaves the title unchanged.
     static uint64_t owner=UINT64_C(0x4000000000000000);
     uint64_t token=++owner;
     struct timespec tv;clock_gettime(CLOCK_MONOTONIC,&tv);
     uint32_t now=(uint32_t)((uint64_t)tv.tv_sec*1000u+tv.tv_nsec/1000000u);
     float x=role==0?.12f:.25f,y=.90f;
     if(!usm_pad_native_pointer_begin(token,x,y,now)){duo_config_clear();return;}
     dispatch_after(dispatch_time(DISPATCH_TIME_NOW,90*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
       struct timespec done;clock_gettime(CLOCK_MONOTONIC,&done);
       uint32_t when=(uint32_t)((uint64_t)done.tv_sec*1000u+done.tv_nsec/1000000u);
       if(!usm_pad_native_pointer_finish(token,x,y,weakController.playing,when))duo_config_clear();
     });
   });
 }];
''')
p.write_text(s)
