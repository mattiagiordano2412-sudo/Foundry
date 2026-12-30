from pathlib import Path
import os
rt=Path(os.environ['USM_DUO_BASE'])
p=Path('hud.c');s=p.read_text()
s=s.replace('    if(msg==0x0201u)usm_free_menu_down','''    extern bool duo_choice(unsigned,int,int,bool,uint64_t);
    if(duo_choice(msg,x,y,ready,t)){usm_free_menu_cancel(&r8_free_menu);return;}
    if(msg==0x0201u)usm_free_menu_down''')
s=s.replace('usm_free_registry_restore();vlog("[FREE] returned','extern void duo_leave(void);duo_leave();usm_free_registry_restore();vlog("[FREE] returned')
s=s.replace(' float *xyz=dst+12;', ' extern void duo_points(const float*,const float*);duo_points(src,dst);\n float *xyz=dst+12;')
s=s.replace('if(!peer_diag_on()||!remote_mesh_probe_on()', 'extern int duo_role(void);if(!duo_role()||!peer_diag_on()||!remote_mesh_probe_on()')
p.write_text(s)
s=(rt/'options_menu.c').read_text()
anchor='    if(!g_open&&!options_show_fps()&&!show_free&&!show_pc_back)return;'
assert s.count(anchor)==1,'R9 menu overlay anchor missing'
s=s.replace(anchor, '''    extern int duo_labels(char [2][32],float [2][2]);
    char dn[2][32];float at[2][2];int labels=g_open||show_free||show_pc_back?0:duo_labels(dn,at);
    if(!g_open&&!options_show_fps()&&!show_free&&!show_pc_back&&!labels)return;''')
i=s.index('        draw_rect(64,597');j=s.index('        usm_free_title_art_ready(true)',i)
s=s[:i]+'''        extern int duo_page(void);int page=duo_page();
        for(int i=page?0:1;i<3;i++){
         int x=!page&&i==1?64:64+170*i,w=!page&&i==1?332:164;
         const char *label=page?(i==0?"HOST":i==1?"JOIN":"BACK"):(i==1?"FREE ROAM":"DUO");
         draw_rect(x,597,w,99,.025f,.02f,.025f,.98f);
         draw_rect(x+5,602,w-10,89,.38f,.06f,.045f,.96f);flush_verts(0);
         draw_text_box(x+7,606,w-14,80,3.2f,label,1,1,.76f,.40f,1);flush_verts(1);
        }
'''+s[j:]
s=s.replace('    /* FPS Counter overlay if enabled */','''    if(labels&&s_original_font){
     for(int k=0;k<2;k++)if(labels&(1<<k)){
      float x=at[k][0]*1280,y=at[k][1]*720-24;
      if(!k&&labels==3&&fabsf(at[0][0]-at[1][0])<.16f&&fabsf(at[0][1]-at[1][1])<.07f)y+=44;
      float w=fminf(210,48+strlen(dn[k])*18);x=fmaxf(w*.5f,fminf(x,1280-w*.5f));
      draw_rect(x-w/2,y-20,w,40,.025,.015,.018,.76);flush_verts(0);
      draw_text_box(x-w/2+4,y-18,w-8,36,1.56f,dn[k],1,1,k?.76:1,k?.4:1,1);flush_verts(1);
     }
     if(!options_show_fps()){cleanup_gui_gl_state();return;}
    }
    /* FPS Counter overlay if enabled */''')
Path('options.c').write_text(s)
s=(rt/'gl.c').read_text().replace('        g_world_draws++;','''        { if(++g_world_draws==30){extern void duo_project(const float*,const float*);duo_project(g_main->transform[2],g_main->transform[3]);}}''')
Path('draw.c').write_text(s)
p=Path('hud.c')
s=p.read_text().replace('LD32(name)!=0xeef8a4b7u||LD32(mesh+0x10)!=66||LD32(mesh+8)!=10','LD32(name)-0xeef8a4b7u>2u||LD32(mesh+0x10)!=66||LD32(mesh+8)!=(LD32(name)==0xeef8a4b7u?10u:LD32(name)==0xeef8a4b8u?15u:6u)')
s=s.replace(' uint64_t rig=0xeef8a4b7u;', ''' static uint32_t lastLod;
 if(lastLod!=LD32(name)){lastLod=LD32(name);vlog("[LOD] %08x\\n",lastLod);}
 uint64_t rig=0xeef8a4b7u;''')
p.write_text(s)
p=Path('hud.c');s=p.read_text().replace(' if(peer){static _Atomic unsigned total;', ' if(peer){extern void duo_next(void);duo_next();static _Atomic unsigned total;')
p.write_text(s)
p=Path('draw.c');s=p.read_text().replace('static uint32_t g_world_draws;', '''static int duo_pending;
void duo_next(void){duo_pending=1;}
static uint32_t g_world_draws;''').replace('    patch_state();\n    RT(0);','''    if(duo_pending){duo_pending=0;extern void duo_skin(const float*);duo_skin((const float*)g_main->vsc);}
    patch_state();
    RT(0);''')
p.write_text(s)
p=Path('hud.c')
p.write_text(p.read_text().replace('if(peer){extern void duo_next(void);duo_next();','if(peer||match){extern void duo_next(int);duo_next(peer?2:1);} if(peer){'))
p=Path('draw.c')
p.write_text(p.read_text().replace('duo_next(void){duo_pending=1;', 'duo_next(int tag){duo_pending=tag;').replace('duo_pending=0;extern void duo_skin(const float*);duo_skin((const float*)g_main->vsc);','int tag=duo_pending;duo_pending=0;extern void duo_skin(int,const float*);duo_skin(tag,(const float*)g_main->vsc);').replace('{ if(++g_world_draws==30){extern void duo_project(const float*,const float*);duo_project(g_main->transform[2],g_main->transform[3]);}}','g_world_draws++;'))
p=Path('hud.c')
s=p.read_text().replace('static void peer_diag_submit(Ctx*c){','''static void peer_diag_submit(Ctx*c){
 if(title_mem(c->esp,20)&&LD32(c->esp)==0x4f9bb8u&&title_mem(LD32(0x95c770u),0x234)&&c->esi==LD32(LD32(0x95c770u)+0x230)){
  static unsigned traces;
  if(++traces%160==0){uint32_t m=LD32(c->esp+4),p=LD32(c->esp+12),g=LD32(0x968518u);
   if(title_mem(m,32)&&title_mem(LD32(m),4)&&title_mem(p,16)&&title_mem(g,0x44))
    vlog("[SOURCE] id=%x flags=%x ctl=%d modal=%d/%d/%d mgr=%x/%x scene=%d/%d\\n",LD32(LD32(m)),LD32(p),usm_pad_context_mode(),pause_recent(),tutorial_recent(),usm_loading_active(),LD32(g+0x3c),LD32(g+0x40),LD8(0x96ff99u),LD8(0x96ff9au));
  }
 }''')
p.write_text(s)

s=s.replace('if(now<prev&&tls&&atomic_load(&peer_owner_ctx)==(uintptr_t)c){','''if(atomic_load(&peer_owner_ctx)==(uintptr_t)c){extern void live_pulse(uint64_t);live_pulse(usm_now_ns());}
 if(now<prev&&tls&&atomic_load(&peer_owner_ctx)==(uintptr_t)c){''')
p.write_text(s)
