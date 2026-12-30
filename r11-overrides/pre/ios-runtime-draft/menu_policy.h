#pragma once
#include <stdbool.h>
#include <stdint.h>
/* One right-hand menu column, exact shared 640×480 logical space.
 * Seven rows and 52pt nominal touch height at 390pt landscape. */
enum { TITLE_CONTINUE,TITLE_NEW,TITLE_LOAD,TITLE_FREE,TITLE_DUO,TITLE_OPTIONS,TITLE_QUIT,TITLE_ROWS };
enum { TITLE_MAIN,TITLE_DUO_PAGE,TITLE_OPTIONS_PAGE };
#define TITLE_LEFT 346
#define TITLE_RIGHT 622
#define TITLE_TOP 16
#define TITLE_H 64
static inline int title_slot_at(int x,int y){return x>=TITLE_LEFT&&x<TITLE_RIGHT&&y>=TITLE_TOP&&y<TITLE_TOP+TITLE_H*TITLE_ROWS?(y-TITLE_TOP)/TITLE_H:-1;}
static inline float title_slot_center(int slot){return TITLE_TOP+TITLE_H*(slot+.5f);}
static inline int title_original_slot(unsigned i){static const int map[6]={TITLE_CONTINUE,TITLE_NEW,TITLE_LOAD,-1,TITLE_OPTIONS,TITLE_QUIT};return i<6?map[i]:-1;}
static inline int title_native_row(int page,int slot){if(page==TITLE_OPTIONS_PAGE){if(slot==1)return 4;if(slot==2)return 3;return -1;}if(page!=TITLE_MAIN)return -1;switch(slot){case TITLE_CONTINUE:return 0;case TITLE_NEW:return 1;case TITLE_LOAD:return 2;case TITLE_QUIT:return 5;default:return -1;}}
static inline int title_scroll_clamp(int top,int count,int rows){int max=count>rows?count-rows:0;return top<0?0:top>max?max:top;}
static inline int title_scroll_focus(int top,int row,int count,int rows){if(row<top)top=row;else if(row>=top+rows)top=row-rows+1;return title_scroll_clamp(top,count,rows);}
