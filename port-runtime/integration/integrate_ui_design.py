from pathlib import Path
import sys,shutil,re
def x(s,a,b):
 if s.count(a)!=1:raise RuntimeError('anchor '+a[:120]+' '+str(s.count(a)))
 return s.replace(a,b)
def update_header(s):
 s=x(s,'#include "shader_patch.h"','#include "shader_patch.h"\n#include "ui_design.h"')
 return x(s,'USMShaderView shader;','USMShaderView shader;bool ui_design_present;USMUIDesign ui_design;')
def update_parser(s):
 return x(s,'  }else if(hash==USM_PATCH_SHADER_ID){','  }else if(hash==USM_PATCH_UI_DESIGN_ID){\n   if(!usm_ui_design_decode(p+at,size,&v.ui_design))return false;v.ui_design_present=true;\n  }else if(hash==USM_PATCH_SHADER_ID){')
def update_store(s):
 return s+'\nconst USMUIDesign*usm_patch_ui_design(void){return active_view&&active_view->ui_design_present?&active_view->ui_design:NULL;}\n'
def menu_layout(s):
 s=x(s,'#pragma once','#pragma once\n#include "design_model.h"\nstatic inline const USMUIDesign*usm_menu_design(void){\n#ifdef USM_UPDATE_ENABLED\n const USMUIDesign*p=usm_patch_ui_design();return usm_ui_design_valid(p)?p:NULL;\n#else\n return NULL;\n#endif\n}\nstatic inline UIDesignGeometry usm_menu_geometry(void){return usm_ui_geometry(usm_menu_design());}')
 for macro,field in [('ROW_TOP','row_top'),('ROW_HEIGHT','row_height'),('ROWS','rows'),('ROW_LEFT','left'),('ROW_RIGHT','right'),('VALUE_LEFT','value'),('PREV_RIGHT','prev'),('NEXT_LEFT','next')]:
  s,n=re.subn(r'#define USM_MENU_'+macro+r' [^\n]+','#define USM_MENU_'+macro+' (usm_menu_geometry().'+field+')',s);assert n==1,macro
 s=x(s,'return (USMMenuHit){USM_HIT_TAB,tab};','return (USMMenuHit){USM_HIT_TAB,(int)usm_ui_tab_at(usm_menu_design(),(unsigned)tab)};')
 return s
def options(s):
 s=x(s,'    if (g_open) refresh_ram_row();','    if(g_open){const USMUIDesign*p=usm_menu_design();if(p){g_tab=p->home;g_row=0;}refresh_ram_row();}')
 s=x(s,'        g_open = 0;\n        usm_pad_menu_set_open(false);','        if(usm_ui_back_to_home(usm_menu_design(),(unsigned)g_tab)){g_tab=usm_menu_design()->home;g_row=0;menu_confirm=-1;return;}\n        g_open = 0;\n        usm_pad_menu_set_open(false);')
 s=x(s,'g_tab = (g_tab + VISIBLE_TABS - 1) % VISIBLE_TABS;','g_tab = (int)usm_ui_tab_cycle(usm_menu_design(),(unsigned)g_tab,-1);')
 s=x(s,'g_tab = (g_tab + 1) % VISIBLE_TABS;','g_tab = (int)usm_ui_tab_cycle(usm_menu_design(),(unsigned)g_tab,1);')
 s=x(s,'float tab_x = 80.0f + g_tab * tab_spacing;','float tab_x = 80.0f + usm_ui_tab_pos(usm_menu_design(),g_tab) * tab_spacing;')
 s=x(s,'    draw_rect(60,8,screen_w-120,screen_h-24,.025f,.02f,.025f,.91f);','    const USMUIDesign*design=usm_menu_design();unsigned theme=design?design->theme:0;float font_scale=usm_menu_geometry().font;\n    draw_rect(60,8,screen_w-120,screen_h-24,theme==1?.018f:.025f,theme==1?.034f:.02f,theme==1?.055f:.025f,.91f);')
 s=x(s,'draw_rect(tab_x, USM_MENU_TAB_TOP+4, tab_spacing-6.0f, USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP-8, .46f,.075f,.055f,.98f);','draw_rect(tab_x, USM_MENU_TAB_TOP+4, tab_spacing-6.0f, USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP-8, theme==1?.10f:theme==2?.29f:.46f,theme==1?.24f:.075f,theme==1?.36f:.055f,.98f);')
 s=x(s,'        float tx=80+t*tab_spacing;','        float tx=80+t*tab_spacing;int actual=(int)usm_ui_tab_at(design,t);')
 s=x(s,'s_original_font?2.9f:2.45f,kTabNames[t],1,t==g_tab?1:.96f,t==g_tab?.95f:.73f,t==g_tab?.84f:.40f','font_scale*(s_original_font?2.9f:2.45f),kTabNames[actual],1,actual==g_tab?1:.96f,actual==g_tab?.95f:.73f,actual==g_tab?.84f:.40f')
 s=x(s,'draw_text_box(96,ry+8,530,84,s_original_font?3.2f:2.5f','draw_text_box(USM_MENU_ROW_LEFT+21,ry+8,USM_MENU_VALUE_LEFT-USM_MENU_ROW_LEFT-45,USM_MENU_ROW_HEIGHT-16,font_scale*(s_original_font?3.2f:2.5f)')
 s=x(s,'USM_MENU_NEXT_LEFT-USM_MENU_PREV_RIGHT-16,84,s_original_font?3.1f:2.4f','USM_MENU_NEXT_LEFT-USM_MENU_PREV_RIGHT-16,USM_MENU_ROW_HEIGHT-16,font_scale*(s_original_font?3.1f:2.4f)')
 s=s.replace(',92,3.0f,"<"',',USM_MENU_ROW_HEIGHT-8,3.0f*font_scale,"<"').replace(',92,3.0f,">"',',USM_MENU_ROW_HEIGHT-8,3.0f*font_scale,">"')
 s=x(s,'s_original_font?3.1f:2.5f,"Close"','font_scale*(s_original_font?3.1f:2.5f),"Close"')
 return s
def touch(s):
 s=x(s,'#include "layout_profile.h"','#include "layout_profile.h"\n#include "design_model.h"\n_Static_assert(USM_MAP==7&&USM_CENTER==8&&USM_OPTIONS==9,"signed UI action ABI");')
 s=x(s,'return usm_ui_layout_context_profile(keys,l,t,w,h,mode,bank,tools,prompt,live,usm_patch_layout());','''size_t n=usm_ui_layout_context_profile(keys,l,t,w,h,mode,bank,tools,prompt,live,usm_patch_layout());
 const USMUIDesign*p=usm_patch_ui_design();
 if(usm_ui_design_valid(p)&&mode==USM_TOUCH_WORLD&&!tools&&w>=380&&h>=220){
   for(unsigned i=0;i<p->quick_count;i++){
     const USMQuickAction*a=&p->quick[i];if(!usm_ui_quick_visible(a,live,tools))continue;
     UIDesignRect box=usm_ui_quick_rect(l,t,w,a->slot);bool ok=box.x>=l&&box.y>=t&&box.x+box.w<=l+w&&box.y+box.h<=t+h;
     for(size_t j=0;j<n&&ok;j++){const USMUIKey*k=&keys[j];if(k->action==a->action||(box.x<k->x+k->w+4&&box.x+box.w+4>k->x&&box.y<k->y+k->h+4&&box.y+box.h+4>k->y))ok=false;}
     if(ok)usm_ui_add(keys,&n,a->action,box.x+24,box.y+24,48);
   }
 }
 return n;''')
 return s
def update_dir(root):
 for n,t in [('usm_update.h',update_header),('usm_update.c',update_parser),('update_store.c',update_store)]:
  p=root/n;p.write_text(t(p.read_text()))
 for n in ('ui_design.h','design_model.h'):shutil.copyfile(Path(__file__).parent/n,root/n)
 p=root/'apply_platform.py';s=p.read_text();s=x(s,"'shader_patch.h','shader_render.h'):","'shader_patch.h','shader_render.h','ui_design.h','design_model.h'):");s=x(s,"'android_patch_jni.c'):","'android_patch_jni.c','ui_design.h','design_model.h'):");p.write_text(s)
if __name__=='__main__':
 root=Path(sys.argv[1]);mode=sys.argv[2]
 if mode=='update':update_dir(root)
 else:
  fn={'menu':menu_layout,'options':options,'touch':touch}[mode]
  root.write_text(fn(root.read_text()))
