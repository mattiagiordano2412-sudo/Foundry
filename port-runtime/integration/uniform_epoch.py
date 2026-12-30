"""Lossless renderer-only uniform group fast path; exact C_PATCH epochs.
No shader, GL state, uniform values, geometry, culling or guest changes.
Apply to latest generated gl.c, copy uniform_epoch.h next to integration headers.
"""
def transform(s):
 def rep(k,v):
  nonlocal s
  assert s.count(k)==1,(k,s.count(k));s=s.replace(k,v)
 rep('#include "world_fog_state.h"','#include "world_fog_state.h"\n#include "uniform_epoch.h"')
 rep('static D3DState g_rst;                /* the render thread\'s copy */','static D3DState g_rst;                /* the render thread\'s copy */\nstatic USMUniformEpoch g_uniform_epoch={1,1};')
 rep('    float (*sh)[4];  /* the last values sent to its uniforms (uni), allocated at first use */','    float (*sh)[4];  /* the last values sent to its uniforms (uni), allocated at first use */\n    USMUniformEpoch uniform_seen; /* only skips exact unchanged C_PATCH banks */')
 rep('    p->prog = pr;\n    glUseProgram(pr);','    p->prog = pr;\n    free(p->sh);p->sh=NULL;p->uniform_seen=(USMUniformEpoch){0,0}; /* GL link resets uniform state */\n    glUseProgram(pr);')
 rep('    if (p->vc >= 0) uni_vc(p, (const float (*)[4])st.vsc);\n    for (int i = 0; i < p->nvc; i++) uni(p, p->vcr[i], p->vcl[i], 1, (const float*)st.vsc[p->vcr[i]]);\n    if (p->pc >= 0) uni(p, U_PC, p->pc, 8, (const float*)st.psc);', '''    if ((p->vc>=0||p->nvc) && usm_uniform_check(g_uniform_epoch.vc,p->uniform_seen.vc,p->sh!=NULL,g_gc_off)) {
        bool had_shadow=p->sh!=NULL; /* transient allocation failure must not stamp a partial bank */
        if (p->vc >= 0) uni_vc(p, (const float (*)[4])st.vsc);
        for (int i = 0; i < p->nvc; i++) uni(p, p->vcr[i], p->vcl[i], 1, (const float*)st.vsc[p->vcr[i]]);
        p->uniform_seen.vc=usm_uniform_seen(g_uniform_epoch.vc,had_shadow&&p->sh!=NULL,g_gc_off);
    }
    if (p->pc>=0 && usm_uniform_check(g_uniform_epoch.pc,p->uniform_seen.pc,p->sh!=NULL,g_gc_off)) {
        bool had_shadow=p->sh!=NULL;
        uni(p, U_PC, p->pc, 8, (const float*)st.psc);
        p->uniform_seen.pc=usm_uniform_seen(g_uniform_epoch.pc,had_shadow&&p->sh!=NULL,g_gc_off);
    }''')
 rep('            const uint8_t* v=q+4;size_t left=h->size-4;','            const uint8_t* v=q+4;size_t left=h->size-4;\n            bool vc_changed=false,pc_changed=false;')
 rep('                memcpy((uint8_t*)&g_rst+off,v,len);v+=len;left-=len;', '''                vc_changed=vc_changed||usm_uniform_overlap(off,len,offsetof(D3DState,vsc),96*sizeof g_rst.vsc[0]);
                pc_changed=pc_changed||usm_uniform_overlap(off,len,offsetof(D3DState,psc),8*sizeof g_rst.psc[0]);
                memcpy((uint8_t*)&g_rst+off,v,len);v+=len;left-=len;''')
 rep('                if(g_gc_state&&usm_patch_raster(off,len))g_gc_state=0;\n            }\n            break;', '''                if(g_gc_state&&usm_patch_raster(off,len))g_gc_state=0;
            }
            if(vc_changed)usm_uniform_advance(&g_uniform_epoch.vc);
            if(pc_changed)usm_uniform_advance(&g_uniform_epoch.pc);
            break;''')
 return s
