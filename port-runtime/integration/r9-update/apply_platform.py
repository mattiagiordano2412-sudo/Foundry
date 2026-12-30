#!/usr/bin/env python3
"""Apply into caller-owned release staging paths. Refuses missed anchors. No keys generated or assets copied."""
import sys,pathlib,shutil,re
root=pathlib.Path(__file__).parent
kind,rt,ui=sys.argv[1:4];rt=pathlib.Path(rt);ui=pathlib.Path(ui)
def swap(p,a,b):
 s=p.read_text()
 if s.count(a)!=1: raise RuntimeError(f'{p}: expected one anchor: {a}')
 p.write_text(s.replace(a,b))
def prepend(p,text):p.write_text(text+'\n'+p.read_text())
if kind=='android':
 for n in ('allowlist.h','usm_update.c','usm_update.h','update_store.c','update_store.h','android_patch_jni.c'):
  shutil.copyfile(root/n,rt/n)
 shutil.copyfile(root/'PatchBridge.java',ui/'PatchBridge.java')
 p=rt/'texmod.c';prepend(p,'#include "update_store.h"')
 swap(p,'uint8_t is_dds, world;','uint8_t is_dds, world; const uint8_t*signed_dds;size_t signed_n;')
 swap(p,'    qsort(g_ent, g_nent, sizeof *g_ent, cmp_ent);','''    const USMUpdateView *updates=usm_update_selected();
    if(updates)for(unsigned j=0;j<updates->count;j++){
        const USMUpdateItem*u=&updates->item[j];Entry e={.hash=u->hash,.pack=-2,.is_dds=1,.signed_dds=u->dds,.signed_n=u->length};add_entry(e);
    }
    qsort(g_ent, g_nent, sizeof *g_ent, cmp_ent);''')
 swap(p,'    if (e->pack < 0) {\n        FILE* fp = fopen(e->path, "rb");','''    if(e->pack==-2){n=e->signed_n;buf=malloc(n);if(!buf)return NULL;memcpy(buf,e->signed_dds,n);}else
    if (e->pack < 0) {
        FILE* fp = fopen(e->path, "rb");''')
 p=ui/'GameActivity.java'
 swap(p,'private DuoLobby duoLobby;', 'private DuoLobby duoLobby; private PatchBridge patches;')
 swap(p,'duoLobby = new DuoLobby(this);','duoLobby = new DuoLobby(this); if(PatchBridge.init(this))patches=new PatchBridge(this);')
 swap(p,'        setContentView(root);','''        if(patches!=null){FrameLayout.LayoutParams patchLayout=new FrameLayout.LayoutParams(-2,-2,android.view.Gravity.BOTTOM|android.view.Gravity.RIGHT);root.addView(patches.controls,patchLayout);patches.controls.setVisibility(View.GONE);}
        setContentView(root);''')
 swap(p,'    void refreshNativeTouch() {','''    @Override protected void onActivityResult(int request,int result,android.content.Intent data){super.onActivityResult(request,result,data);if(request==PatchBridge.REQUEST&&patches!=null)patches.result(result,data);}
    void refreshNativeTouch() {
        if(patches!=null)patches.sync((NativeBridge.screenState()&4)!=0);''')
 # dispatch button before native intercept while it is visible; lock pointer to Android button for sequence
 swap(p,'    private boolean pressedStart,profileKeyboard;','    private boolean pressedStart,profileKeyboard,patchTouch;')
 swap(p,'        int a=e.getActionMasked(),idx=e.getActionIndex();','''        int a=e.getActionMasked(),idx=e.getActionIndex();
        if(patches!=null&&a==MotionEvent.ACTION_DOWN&&patches.controls.getVisibility()==View.VISIBLE){android.graphics.Rect hit=new android.graphics.Rect();patches.controls.getGlobalVisibleRect(hit);patchTouch=hit.contains((int)e.getRawX(),(int)e.getRawY());}
        if(patchTouch){boolean handled=super.dispatchTouchEvent(e);if(a==MotionEvent.ACTION_UP||a==MotionEvent.ACTION_CANCEL)patchTouch=false;return handled;}''')
 p=ui/'TouchControlsView.java'
 swap(p,'icon.setAlpha(Math.round(alpha*255));','''if(!down){if(PatchBridge.value(6,0)==1)alpha=Math.max(alpha,.75f);alpha=Math.max(.35f,alpha*PatchBridge.value(4,100)/100f);}
                icon.setAlpha(Math.round(alpha*255));''')
elif kind=='ios':
 # Existing sources use same file names, preserve build include paths.
 dest=pathlib.Path(sys.argv[4])
 for n in ('allowlist.h','usm_update.c','usm_update.h','update_store.c','update_store.h','ios_verify.m','UpdateBadge.h','UpdateBadge.m','UpdateCoordinator.h','UpdateCoordinator.m','ShardFetch.m','ShardFetch.h','shard_url.c','shard_url.h','update_status.h','update_status.c','layout_profile.h','patch_module.h','content_overlay.c','content_overlay.h','external_catalog.c','external_catalog.h','resource_overlay.c','shard_manifest.c','shard_manifest.h','shard_store.c','shard_store.h','script_guard.c','script_guard.h','wbk_validate.c','wbk_validate.h','script_record.c','script_record.h','movie_media.h','dispatch_vm.c','dispatch_vm.h','dispatch_guest.c','dispatch_guest.h','dispatch_host.c','dispatch_build_id.c','dispatch_build_id.h','swing_gate.c','swing_gate.h','swing_contract.c','swing_contract.h','shader_patch.h','shader_render.h','ui_design.h','design_model.h','ui_graph.h','core_aggregate.c','core_aggregate.h','core_startup.c','core_startup.h','entry_gate.h','math_contract.c','math_contract.h','core_host.c','duo_rules.c','duo_rules.h','duo_rules_record.h','objective_store.c','objective_store.h','objective_runtime.c','objective_runtime.h'):
  shutil.copyfile(root/n,dest/n)
 p=ui/'USMTouchView.m';prepend(p,'#ifdef USM_UPDATE_ENABLED\n#include "update_store.h"\n#else\n#define usm_patch_value(id,fallback) (fallback)\n#endif')
 swap(p,'CGFloat opacity=usm_ui_opacity(a,active,world?promptMask:0,world&&meterTag,world&&swinging);','''CGFloat opacity=usm_ui_opacity(a,active,world?promptMask:0,world&&meterTag,world&&swinging);
  if(!active){if(usm_patch_value(USM_PATCH_TOUCH_POLICY,0)==1)opacity=MAX(opacity,.75);opacity=MAX(.35,opacity*usm_patch_value(USM_PATCH_TOUCH_OPACITY,100)/100.0);}''')
else:raise RuntimeError('platform')
p=rt/'options_menu.c'
if kind=='ios':prepend(p,'#ifdef USM_UPDATE_ENABLED\n#include "update_store.h"\n#else\n#define usm_patch_value(id,fallback) (fallback)\n#endif')
else:prepend(p,'#include "update_store.h"')
for name,key in [('options_get_cam_invert_x','USM_PATCH_CAMERA_X'),('options_get_cam_invert_y','USM_PATCH_CAMERA_Y')]:
 s=p.read_text();pat=r'(int '+name+r'\(void\)\s*\{[^}]*?)return \(idx == 1\);'
 s,n=re.subn(pat,r'\1return usm_patch_value('+key+r',idx==1);',s);assert n==1; p.write_text(s)
swap(p,'return s[idx];','return usm_patch_value(USM_PATCH_CAMERA_GAIN,(int)(s[idx]*100.f))/100.f;')
swap(p,'return v>=0&&v<=3?v:0;','return usm_patch_value(USM_PATCH_COLOR_GRADE,v>=0&&v<=3?v:0);')
print('Applied updater to staging',kind)
