from pathlib import Path
import sys
d=Path(sys.argv[1])
def rep(s,a,b):
 assert s.count(a)==1,(a,s.count(a));return s.replace(a,b)
p=d/'hud.c';s=p.read_text()
a='extern int duo_role(void);if(!duo_role()||!peer_diag_on()||!remote_mesh_probe_on()||!usm_free_mode_active()'
s=rep(s,a,'extern int duo_role(void);extern bool live_objectives_enabled(void);extern void dr_obj_solo_pose(const float*,uint64_t);bool duo=duo_role()!=0;if((!duo&&!live_objectives_enabled())||(duo&&(!peer_diag_on()||!remote_mesh_probe_on()))||!usm_free_mode_active()')
# Existing validated original hero/mesh/main render gate before peer allocations.
a=' uint32_t bind=LD32(mesh+0x14);if(!title_mem(bind,66*64))return;'
s=rep(s,a,''' if(!duo){float pos[3]={LDF32(matrix+48),LDF32(matrix+52),LDF32(matrix+56)};dr_obj_solo_pose(pos,usm_now_ns());return;}
'''+a)
p.write_text(s)
p=d/'options.c';s=p.read_text()
s=rep(s,'    if(!g_open&&!options_show_fps()&&!show_free&&!show_pc_back&&!labels)return;','''    extern bool dr_obj_text(char*);extern bool dr_obj_enabled(void);
    char objective[160];bool objectiveVisible=!g_open&&!show_free&&!show_pc_back&&usm_free_mode_active()&&usm_pad_context_mode()==USM_TOUCH_WORLD&&dr_obj_text(objective);
    if(!g_open&&!options_show_fps()&&!show_free&&!show_pc_back&&!labels&&!objectiveVisible)return;''')
s=rep(s,'const char *label=page?(i==0?"HOST":i==1?"JOIN":"BACK"):(i==1?"FREE ROAM":"DUO");','const char *label=page?(i==0?"HOST":i==1?"JOIN":"BACK"):(i==1?(dr_obj_enabled()?"FREE ROAM + TASK":"FREE ROAM"):(dr_obj_enabled()?"DUO + TASK":"DUO"));')
s=rep(s,'    if(labels&&s_original_font){','''    if(objectiveVisible){
     draw_rect(380,84,520,48,.025f,.02f,.025f,.82f);flush_verts(0);
     draw_text_box(388,86,504,44,s_original_font?1.8f:1.55f,objective,1,1,.91f,.74f,1);flush_verts(1);
    }
    if(labels&&s_original_font){''')
# Explicit portable prototypes for game/HUD gating if not already present.
s='#include "freeroam_session_mode.h"\n#include "pad.h"\n'+s
p.write_text(s)
