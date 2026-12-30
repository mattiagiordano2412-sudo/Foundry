"""Source transforms for parent's private staging only. No publication/key edits."""
from pathlib import Path
import sys,shutil
def exact(s,a,b):
 if s.count(a)!=1: raise RuntimeError(f'anchor expected exactly once: {a}')
 return s.replace(a,b)
def transform_gl(s):
 s=exact(s,'static GLuint s_post_prog = 0;', '''#ifdef USM_UPDATE_ENABLED
#include "update_store.h"
#include "shader_render.h"
static _Atomic bool s_shader_failure=false,s_shader_checked=false;
bool usm_shader_failed(void){return atomic_load_explicit(&s_shader_failure,memory_order_acquire);}
bool usm_shader_ready(void){
    const USMUpdateView*v=usm_update_selected();
    return !v||(!v->shader.post.body&&!v->shader.framegen.body)||atomic_load_explicit(&s_shader_checked,memory_order_acquire);
}
#endif
static GLuint s_post_prog = 0;''')
 s=exact(s,'    if (s_post_prog) {','''#ifdef USM_UPDATE_ENABLED
    const USMUpdateView* signed_update=usm_update_selected();
    if(signed_update&&(signed_update->shader.post.body||signed_update->shader.framegen.body)){
        if(!usm_shader_try_pair(vs,&signed_update->shader,&s_post_prog,&s_framegen_prog)){
            atomic_store_explicit(&s_shader_failure,true,memory_order_release);
            vlog("Signed shader rejected; stock retained. Rollback requested.\\n");
        }
        atomic_store_explicit(&s_shader_checked,true,memory_order_release);
    }
#endif
    if (s_post_prog) {''')
 # Compile signed shader even when all post-effects disabled; do not activate
 # extra passes or allocate textures solely for validation.
 s=exact(s,'    if (need_post_or_fg) {','''#ifdef USM_UPDATE_ENABLED
    if(!usm_shader_ready())init_post_shaders();
#endif
    if (need_post_or_fg) {''')
 return s
def header(s):
 s=exact(s,'#include "dispatch_vm.h"','#include "dispatch_vm.h"\n#include "shader_patch.h"')
 return exact(s,'DispatchSet guest_dispatch;','DispatchSet guest_dispatch;USMShaderView shader;')
def parser(s):
 return exact(s,'  }else if(hash==USM_PATCH_WASM_ID){','  }else if(hash==USM_PATCH_SHADER_ID){\n   if(!usm_shader_record_decode(p+at,size,&v.shader))return false;\n  }else if(hash==USM_PATCH_WASM_ID){')
def coord(s):
 s=exact(s,'||dispatch_guest_failed())&&!contentFault','||dispatch_guest_failed()||usm_shader_failed())&&!contentFault')
 return exact(s,'BOOL trialReady=titleConfirmed&&prestartReady&&!contentFault;','BOOL trialReady=titleConfirmed&&prestartReady&&!contentFault&&usm_shader_ready();')
def platform(s):
 return exact(s,"'swing_contract.c','swing_contract.h'):","'swing_contract.c','swing_contract.h','shader_patch.h','shader_render.h'):")
if __name__=='__main__':
 root=Path(sys.argv[1]);mode=sys.argv[2]
 if mode=='gl':root.write_text(transform_gl(root.read_text()))
 elif mode=='update':
  for n,t in [('usm_update.h',header),('usm_update.c',parser),('UpdateCoordinator.m',coord),('apply_platform.py',platform)]:
   p=root/n;p.write_text(t(p.read_text()))
  for n in ('shader_patch.h','shader_render.h'):shutil.copyfile(Path(__file__).parent/n,root/n)
 else:raise SystemExit('gl or update')
