#!/usr/bin/env python3
# Source-only opt-in overlay: copies no game data. Apply only to private working checkout.
from pathlib import Path
import shutil,sys
r=Path(sys.argv[1]); here=Path(__file__).parent
p=r/'ios-runtime-draft'/'texmod.c'; app=r/'port-app'/'USMApp.m'; h=r/'ios-runtime-draft'/'hud_fix.c'
texts={p:p.read_text(),app:app.read_text(),h:h.read_text()}
def once(p,a,b):
 s=texts[p];assert s.count(a)==1,(p,a);texts[p]=s.replace(a,b)
once(p,'static Pack* g_pack;', '#ifdef USM_UPDATE_ENABLED\n#include "update_store.h"\n#endif\nstatic Pack* g_pack;')
once(p,'    uint8_t is_dds, world;','    uint8_t is_dds, world;\n#ifdef USM_UPDATE_ENABLED\n    const uint8_t* signed_dds;size_t signed_n;\n#endif')
once(p,'    qsort(g_ent, g_nent, sizeof *g_ent, cmp_ent);','''#ifdef USM_UPDATE_ENABLED
    const USMUpdateView *updates=usm_update_selected();
    if(updates)for(unsigned j=0;j<updates->count;j++){
        const USMUpdateItem*u=&updates->item[j];Entry e={.hash=u->hash,.pack=-2,.is_dds=1,.signed_dds=u->dds,.signed_n=u->length};add_entry(e);
    }
#endif
    qsort(g_ent, g_nent, sizeof *g_ent, cmp_ent);''')
once(p,'    if (e->pack < 0) {\n        FILE* fp = fopen(e->path, "rb");','''#ifdef USM_UPDATE_ENABLED
    if(e->pack==-2){n=e->signed_n;buf=malloc(n);if(!buf)return NULL;memcpy(buf,e->signed_dds,n);}else
#endif
    if (e->pack < 0) {
        FILE* fp = fopen(e->path, "rb");''')
once(h,'void usm_free_title_tick(void){bool title=title_recent();','''#ifdef USM_UPDATE_ENABLED
static _Atomic uint64_t update_title_seen;
bool usm_update_title_visible(void){uint64_t t=usm_now_ns(),last=atomic_load(&update_title_seen);return last&&t>=last&&t-last<180000000ull;}
#endif
void usm_free_title_tick(void){bool title=title_recent();
#ifdef USM_UPDATE_ENABLED
 atomic_store(&update_title_seen,title?usm_now_ns():0);
#endif
''')
once(app,'#import "USMTouchView.h"','#import "USMTouchView.h"\n#ifdef USM_UPDATE_ENABLED\n#import "UpdateCoordinator.h"\nextern bool usm_update_title_visible(void);\n#endif')
once(app,'@property(nonatomic,strong) NSURL *saveURL;','@property(nonatomic,strong) NSURL *saveURL;\n#ifdef USM_UPDATE_ENABLED\n@property(nonatomic,strong) USMUpdateCoordinator *updates;\n@property(nonatomic,strong) NSTimer *updateTimer;\n#endif')
once(app,' self.saveURL=save;',''' self.saveURL=save;
#ifdef USM_UPDATE_ENABLED
 self.updates=[[USMUpdateCoordinator alloc]initWithController:self support:base];
 __weak USMController *weakSelf=self;
 self.updateTimer=[NSTimer scheduledTimerWithTimeInterval:0.1 repeats:YES block:^(NSTimer*t){USMController*c=weakSelf;if(!c){[t invalidate];return;}[c.updates syncTitle:c.playing&&!c.ended&&usm_update_title_visible()];}];
#endif''')
for p,s in texts.items():p.write_text(s)
dest=r/'port-runtime'/'update-native';dest.mkdir(parents=True,exist_ok=True)
for name in 'allowlist.h usm_update.c usm_update.h update_status.c update_status.h update_store.c update_store.h ios_verify.m UpdateBadge.h UpdateBadge.m UpdateCoordinator.h UpdateCoordinator.m'.split():shutil.copy2(here/name,dest/name)
print('merge overlay applied; define USM_UPDATE_ENABLED=1 and compile/link update-native C / Objective-C, Security and UniformTypeIdentifiers; key optional; otherwise feature hidden')
