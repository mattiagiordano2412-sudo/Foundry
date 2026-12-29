"""Coherent per-frame fog classification; no weather/lighting/game timing mutation."""
def one(s,a,b):
 assert s.count(a)==1,(a,s.count(a))
 return s.replace(a,b)
def transform(s):
 s=one(s,'#include "pad.h"','#include "pad.h"\n#include "world_fog_state.h"')
 s=one(s,'static volatile int g_world_fog = 1;',
       '''static int g_world_fog = 1; /* recorder only */
static int r_world_fog = 1; /* renderer only; advanced in ordered C_PRESENT */
static uint32_t r_world_back;''')
 s=one(s,'static uint32_t g_world_back;', 'static _Atomic uint32_t g_world_back;')
 s=one(s,'static int main_scene(const D3DState* s) { return g_world_fog && main_view(s); }',
       'static int main_scene(const D3DState* s) { return (s==&g_rst?r_world_fog:g_world_fog) && main_view(s); }')
 s=one(s,'g_fc_back != g_world_back','g_fc_back != r_world_back')
 s=one(s,'g_fc_back = g_world_back','g_fc_back = r_world_back')
 a='''    static int few;
    int want = g_main->rs[28] && !g_cutscene;
    if (!want || g_world_draws == 0) g_world_fog = few = 0;
    else if (g_world_draws >= 24) g_world_fog = 1, few = 0;
    else if (was && ++few > 12) g_world_fog = few = 0;  /* a dozen frames of few draws in a row: really not the world view */
    else if (!was) g_world_fog = few = 0;'''
 b='''    static USMWorldFogState fog_state={true,0,0};
    extern bool usm_loading_active(void),usm_tutorial_pointer_active(void);
    USMTouchMode ctx=usm_pad_context_mode();
    /* A tutorial can cover the real world without leaving it. */
    bool nonworld=usm_loading_active()||ctx==USM_TOUCH_CINEMATIC||
       (ctx==USM_TOUCH_NATIVE_MENU&&!usm_tutorial_pointer_active());
    g_world_fog=usm_world_fog_step(&fog_state,!!g_main->rs[28],!!g_cutscene,nonworld,g_world_draws);'''
 s=one(s,a,b)
 # An enabled stencil test with D3DCMP_ALWAYS never clips. On actual
 # playable frames the original game flips enable every other frame,
 # while func remains ALWAYS. Excluding it alternates shader fog.
 assert s.count('!st.rs[52] && main_scene(&st)')==2
 s=s.replace('!st.rs[52] && main_scene(&st)','!usm_stencil_clips(st.rs[52],st.rs[56]) && main_scene(&st)')
 s=one(s,'!g_main->rs[52] && main_view(g_main)','!usm_stencil_clips(g_main->rs[52],g_main->rs[56]) && main_view(g_main)')
 # Frame command carries recording state to next frame renderer, after all
 # previous commands have completed; no mutable cross-thread classification.
 s=one(s,'uint32_t world=0;if(h->size>=4)memcpy(&world,q,4);present_(world==1);break;',
       '''uint32_t payload[4]={0};if(h->size>=16)memcpy(payload,q,16);
            present_(payload[0]==1);
            r_world_fog=payload[1]==1;r_world_back=payload[2];break;''')
 s=one(s,'uint32_t *present_cmd=push(C_PRESENT,8);present_cmd[0]=interp_world?1u:0u;present_cmd[1]=0;',
       'uint32_t *present_cmd=push(C_PRESENT,16);present_cmd[0]=interp_world?1u:0u;present_cmd[1]=g_world_fog?1u:0u;present_cmd[2]=g_world_back;present_cmd[3]=0;')
 return s
