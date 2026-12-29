#pragma once
/* Match the renderer's 16:9 logical canvas. Every important target is >=44pt even on a 568x320 landscape canvas. */
#define USM_MENU_WIDTH 1280.0f
#define USM_MENU_HEIGHT 720.0f
#define USM_MENU_TAB_LEFT 80.0f
#define USM_MENU_TAB_TOP 12.0f
#define USM_MENU_TAB_BOTTOM 112.0f
#define USM_MENU_ROW_TOP 124.0f
#define USM_MENU_ROW_HEIGHT 100.0f
#define USM_MENU_ROWS 4
#define USM_MENU_ROW_LEFT 75.0f
#define USM_MENU_ROW_RIGHT 1205.0f
#define USM_MENU_VALUE_LEFT 650.0f
#define USM_MENU_PREV_RIGHT 754.0f
#define USM_MENU_NEXT_LEFT 1100.0f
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
  if(tab>=0&&tab<USM_MENU_TABS)return (USMMenuHit){USM_HIT_TAB,tab};
 }
 if(y>=USM_MENU_ROW_TOP&&y<USM_MENU_ROW_TOP+USM_MENU_ROWS*USM_MENU_ROW_HEIGHT&&x>=USM_MENU_ROW_LEFT&&x<=USM_MENU_ROW_RIGHT){
  int row=scroll_top+(int)((y-USM_MENU_ROW_TOP)/USM_MENU_ROW_HEIGHT);
  if(row<count){USMMenuHitKind kind=x>=USM_MENU_VALUE_LEFT&&x<=USM_MENU_PREV_RIGHT?USM_HIT_PREV:x>USM_MENU_PREV_RIGHT?USM_HIT_NEXT:USM_HIT_ROW;return (USMMenuHit){kind,row};}
 }
 return none;
}

