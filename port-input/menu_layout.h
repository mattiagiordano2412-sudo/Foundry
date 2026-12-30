#pragma once
#include "design_model.h"
static inline const USMUIDesign*usm_menu_design(void){
#ifdef USM_UPDATE_ENABLED
 const USMUIDesign*p=usm_patch_ui_design();return usm_ui_design_valid(p)?p:NULL;
#else
 return NULL;
#endif
}
static inline UIDesignGeometry usm_menu_geometry(void){return usm_ui_geometry(usm_menu_design());}
/* Match the renderer's 16:9 logical canvas. Every important target is >=44pt even on a 568x320 landscape canvas. */
#define USM_MENU_WIDTH 1280.0f
#define USM_MENU_HEIGHT 720.0f
#define USM_MENU_TAB_LEFT 80.0f
#define USM_MENU_TAB_TOP 12.0f
#define USM_MENU_TAB_BOTTOM 112.0f
#define USM_MENU_ROW_TOP (usm_menu_geometry().row_top)
#define USM_MENU_ROW_HEIGHT (usm_menu_geometry().row_height)
#define USM_MENU_ROWS ((int)usm_menu_geometry().rows)
#define USM_MENU_ROW_LEFT (usm_menu_geometry().left)
#define USM_MENU_ROW_RIGHT (usm_menu_geometry().right)
#define USM_MENU_VALUE_LEFT (usm_menu_geometry().value)
#define USM_MENU_PREV_RIGHT (usm_menu_geometry().prev)
#define USM_MENU_NEXT_LEFT (usm_menu_geometry().next)
#define USM_MENU_CLOSE_LEFT 1030.0f
#define USM_MENU_CLOSE_TOP 558.0f
#define USM_MENU_CLOSE_WIDTH 175.0f
#define USM_MENU_CLOSE_HEIGHT 110.0f
#define USM_MENU_TABS 5
typedef enum { USM_HIT_NONE, USM_HIT_TAB, USM_HIT_ROW, USM_HIT_PREV, USM_HIT_NEXT, USM_HIT_CLOSE } USMMenuHitKind;
typedef struct { USMMenuHitKind kind; int index; } USMMenuHit;
static inline USMMenuHit usm_menu_hit(float nx,float ny,int scroll_top,int count){
 float x=nx*USM_MENU_WIDTH,y=ny*USM_MENU_HEIGHT;
 USMMenuHit none={USM_HIT_NONE,-1};
 if(!(nx>=0&&nx<=1&&ny>=0&&ny<=1)||scroll_top<0||count<=0)return none;
 if(y>=USM_MENU_CLOSE_TOP&&y<=USM_MENU_CLOSE_TOP+USM_MENU_CLOSE_HEIGHT&&x>=USM_MENU_CLOSE_LEFT&&x<=USM_MENU_CLOSE_LEFT+USM_MENU_CLOSE_WIDTH)return (USMMenuHit){USM_HIT_CLOSE,0};
 if(y>=USM_MENU_TAB_TOP&&y<=USM_MENU_TAB_BOTTOM&&x>=USM_MENU_TAB_LEFT&&x<USM_MENU_WIDTH-80){
  int tab=(int)((x-USM_MENU_TAB_LEFT)/((USM_MENU_WIDTH-160)/USM_MENU_TABS));
  if(tab>=0&&tab<USM_MENU_TABS)return (USMMenuHit){USM_HIT_TAB,(int)usm_ui_tab_at(usm_menu_design(),(unsigned)tab)};
 }
 if(y>=USM_MENU_ROW_TOP&&y<USM_MENU_ROW_TOP+USM_MENU_ROWS*USM_MENU_ROW_HEIGHT&&x>=USM_MENU_ROW_LEFT&&x<=USM_MENU_ROW_RIGHT){
  int row=scroll_top+(int)((y-USM_MENU_ROW_TOP)/USM_MENU_ROW_HEIGHT);
  if(row<count){USMMenuHitKind kind=x>=USM_MENU_VALUE_LEFT&&x<=USM_MENU_PREV_RIGHT?USM_HIT_PREV:x>USM_MENU_PREV_RIGHT?USM_HIT_NEXT:USM_HIT_ROW;return (USMMenuHit){kind,row};}
 }
 return none;
}


