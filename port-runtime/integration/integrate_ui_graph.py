"""Exact Settings-only native graph transform; absent signed record is stock."""
def x(s,a,b):
 if s.count(a)!=1:raise RuntimeError('anchor '+a[:120]+' '+str(s.count(a)))
 return s.replace(a,b)
def options(s):
 s=x(s,'#include "menu_layout.h"','#include "menu_layout.h"\n#ifdef USM_UPDATE_ENABLED\n#include "ui_graph.h"\nstatic USMGraphState g_graph;\nextern char g_lang_letter;\nstatic bool graph_native_supported(const USMGraph*g){if(!g)return false;for(unsigned i=0;i<g->pages;i++)if(g->page[i].surface==USM_GRAPH_SETTINGS)for(unsigned j=0;j<g->page[i].count;j++)if(g->node[g->page[i].first+j].asset>=10)return false;return true;}\n#endif')
 s=x(s,'    g_open = !g_open;','''    g_open = !g_open;
#ifdef USM_UPDATE_ENABLED
    g_graph.page=0;if(g_open){const USMGraph*g=usm_patch_ui_graph();if(graph_native_supported(g))usm_graph_open(g,USM_GRAPH_SETTINGS,&g_graph);}
#endif''')
 s=x(s,'    USMMenuTouch touch;','''    USMMenuTouch touch;
#ifdef USM_UPDATE_ENABLED
    bool graph_semantic=false;
    if(g_graph.page){
      const USMGraph*g=usm_patch_ui_graph();unsigned action=0;USMGraphEvent e={0};
      u64 back=options_get_swap_ab()?HidNpadButton_A:HidNpadButton_B;
      if(kDown&back){usm_graph_back(g,&g_graph);return;}
      if(!usm_pad_menu_pop(&touch)||touch.scroll||!usm_graph_hit(g,&g_graph,touch.x*1280.f,touch.y*720.f,&e)||!usm_graph_event(g,&g_graph,e,&action))return;
      if(!action)return; /* navigation only; no native side effects */
      if(action<USM_GRAPH_CAMERA_X||action>USM_GRAPH_HAPTICS)return;
      /* Narrow semantic adapter into existing native Controls rows only. */
      g_tab=TAB_CONTROLS;g_row=action==USM_GRAPH_HAPTICS?3:(int)(action-USM_GRAPH_CAMERA_X);
      menu_confirm=-1;kDown=HidNpadButton_Right;graph_semantic=true;
    }
#endif''')
 s=x(s,'    if (usm_pad_menu_pop(&touch)) {','''    if (
#ifdef USM_UPDATE_ENABLED
      !graph_semantic&&
#endif
      usm_pad_menu_pop(&touch)) {''')
 # Insert before render, after glyph and cleanup helpers defined.
 a='void options_menu_render(uint32_t screen_w,uint32_t screen_h){'
 s=x(s,a,'''#ifdef USM_UPDATE_ENABLED
static unsigned graph_locale(void){switch(g_lang_letter){case 'I':case 'i':return 1;case 'F':case 'f':return 2;case 'G':case 'g':case 'D':case 'd':return 3;case 'S':case 's':return 4;default:return 0;}}
static bool graph_native_draw(void){
 const USMGraph*g=usm_patch_ui_graph();const USMGraphPage*p=usm_graph_page(g,g_graph.page);if(!p||p->surface!=USM_GRAPH_SETTINGS)return false;
 draw_rect(32,12,1216,696,.025f,.02f,.025f,.95f);
 for(unsigned i=0;i<p->count;i++){const USMGraphNode*n=&g->node[p->first+i];if(n->kind==USM_GRAPH_BUTTON)draw_rect(n->x,n->y,n->w,n->h,n->style==1?.12f:.33f,n->style==1?.26f:.065f,n->style==1?.38f:.055f,.98f);}
 flush_verts(0);
 for(unsigned i=0;i<p->count;i++){
   const USMGraphNode*n=&g->node[p->first+i];char text[USM_GRAPH_MAX_TEXT+1],line[USM_GRAPH_MAX_TEXT+24];usm_graph_label(n,graph_locale(),text);
   switch(n->action){case USM_GRAPH_CAMERA_X:snprintf(line,sizeof line,"%s [%s]",text,options_get_cam_invert_x()?"ON":"OFF");break;
    case USM_GRAPH_CAMERA_Y:snprintf(line,sizeof line,"%s [%s]",text,options_get_cam_invert_y()?"ON":"OFF");break;
    case USM_GRAPH_HAPTICS:snprintf(line,sizeof line,"%s [%s]",text,s_controls_rows[3].cur?"ON":"OFF");break;
    default:snprintf(line,sizeof line,"%s",text);break;}
   float left=n->x+12,width=n->w-24;
   if(n->asset>=1&&n->asset<=4){const char*const glyph[]={"","<",">","+","*"};draw_text_box(n->x+8,n->y+8,80,n->h-16,3.0f,glyph[n->asset],1,1,.80f,.45f,1);left+=86;width-=86;}
   draw_text_box(left,n->y+8,width,n->h-16,3.0f*n->font/100.f,line,1,1,.95f,.84f,1);
 }
 flush_verts(1);return true;
}
#endif
'''+a)
 s=x(s,'    /* Solid shapes pass (mode = 0) */','''#ifdef USM_UPDATE_ENABLED
    if(g_graph.page&&graph_native_draw()){cleanup_gui_gl_state();return;}
#endif
    /* Solid shapes pass (mode = 0) */''')
 return s
