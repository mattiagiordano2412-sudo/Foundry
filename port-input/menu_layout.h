#pragma once
/* Match the renderer's 16:9 logical canvas; view may have pillarboxes. */
#define USM_MENU_WIDTH 1280.0f
#define USM_MENU_HEIGHT 720.0f
#define USM_MENU_TAB_LEFT 80.0f
#define USM_MENU_TAB_TOP 40.0f
#define USM_MENU_TAB_BOTTOM 98.0f
#define USM_MENU_ROW_TOP 112.0f
#define USM_MENU_ROW_HEIGHT 62.0f
#define USM_MENU_ROWS 7
#define USM_MENU_VALUE_LEFT 720.0f
#define USM_MENU_PREV_RIGHT 790.0f
#define USM_MENU_NEXT_LEFT 1130.0f
#define USM_MENU_CLOSE_LEFT 1110.0f
#define USM_MENU_CLOSE_TOP 632.0f
#define USM_MENU_TABS 5
typedef enum { USM_HIT_NONE, USM_HIT_TAB, USM_HIT_ROW, USM_HIT_PREV, USM_HIT_NEXT, USM_HIT_CLOSE } USMMenuHitKind;
typedef struct { USMMenuHitKind kind; int index; } USMMenuHit;
static inline USMMenuHit usm_menu_hit(float nx,float ny,int scroll_top,int count){
 float x=nx*USM_MENU_WIDTH,y=ny*USM_MENU_HEIGHT;
 USMMenuHit none={USM_HIT_NONE,-1};
 if(!(nx>=0&&nx<=1&&ny>=0&&ny<=1)||scroll_top<0||count<=0)return none;
 if(y>=USM_MENU_CLOSE_TOP&&y<=USM_MENU_CLOSE_TOP+48&&x>=USM_MENU_CLOSE_LEFT&&x<=USM_MENU_CLOSE_LEFT+88)return (USMMenuHit){USM_HIT_CLOSE,0};
 if(y>=USM_MENU_TAB_TOP&&y<=USM_MENU_TAB_BOTTOM&&x>=USM_MENU_TAB_LEFT&&x<USM_MENU_WIDTH-80){
  int tab=(int)((x-USM_MENU_TAB_LEFT)/((USM_MENU_WIDTH-160)/USM_MENU_TABS));
  if(tab>=0&&tab<USM_MENU_TABS)return (USMMenuHit){USM_HIT_TAB,tab};
 }
 if(y>=USM_MENU_ROW_TOP&&y<USM_MENU_ROW_TOP+USM_MENU_ROWS*USM_MENU_ROW_HEIGHT&&x>=75&&x<=USM_MENU_WIDTH-75){
  int row=scroll_top+(int)((y-USM_MENU_ROW_TOP)/USM_MENU_ROW_HEIGHT);
  if(row<count){USMMenuHitKind kind=x>=USM_MENU_VALUE_LEFT&&x<=USM_MENU_PREV_RIGHT?USM_HIT_PREV:x>=USM_MENU_NEXT_LEFT?USM_HIT_NEXT:USM_HIT_ROW;return (USMMenuHit){kind,row};}
 }
 return none;
}
