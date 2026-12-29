#include "../menu_layout.h"
#include <assert.h>
#include <stdio.h>
#include <math.h>
static USMMenuHit hit(float x,float y,int top,int n){return usm_menu_hit(x/USM_MENU_WIDTH,y/USM_MENU_HEIGHT,top,n);}
int main(void){
 int n=16, checks=0;
 const float sizes[][2]={{568,320},{667,375},{812,375},{844,390},{932,430}};
 for(unsigned k=0;k<sizeof sizes/sizeof *sizes;k++){
  const float scale=fminf(sizes[k][0]/USM_MENU_WIDTH,sizes[k][1]/USM_MENU_HEIGHT);
  assert((USM_MENU_TAB_BOTTOM-USM_MENU_TAB_TOP)*scale>=44);checks++;
  assert(USM_MENU_ROW_HEIGHT*scale>=44);checks++;
  assert((USM_MENU_PREV_RIGHT-USM_MENU_VALUE_LEFT)*scale>=44);checks++;
  assert((USM_MENU_ROW_RIGHT-USM_MENU_NEXT_LEFT)*scale>=44);checks++;
  assert(USM_MENU_CLOSE_HEIGHT*scale>=44&&USM_MENU_CLOSE_WIDTH*scale>=44);checks++;
  assert((USM_MENU_HEIGHT-USM_MENU_CLOSE_TOP-USM_MENU_CLOSE_HEIGHT)*scale>=23);checks++;
 }
 for(int i=0;i<USM_MENU_TABS;i++){USMMenuHit h=hit(80+224*i+112,62,0,n);assert(h.kind==USM_HIT_TAB&&h.index==i);checks++;}
 for(int top=0;top<=n-USM_MENU_ROWS;top++)for(int i=0;i<USM_MENU_ROWS;i++){
  float y=USM_MENU_ROW_TOP+i*USM_MENU_ROW_HEIGHT+50;USMMenuHit h=hit(200,y,top,n);assert(h.kind==USM_HIT_ROW&&h.index==top+i);checks++;
  h=hit(701,y,top,n);assert(h.kind==USM_HIT_PREV&&h.index==top+i);checks++;
  h=hit(960,y,top,n);assert(h.kind==USM_HIT_NEXT&&h.index==top+i);checks++;
  h=hit(1150,y,top,n);assert(h.kind==USM_HIT_NEXT&&h.index==top+i);checks++;
 }
 assert(hit(1100,610,0,n).kind==USM_HIT_CLOSE);checks++;
 assert(hit(1019,610,0,n).kind==USM_HIT_NONE);checks++;
 assert(hit(1100,680,0,n).kind==USM_HIT_NONE);checks++;
 assert(hit(200,490,0,2).kind==USM_HIT_NONE);checks++;
 assert(hit(10,300,0,n).kind==USM_HIT_NONE);checks++;
 assert(hit(120,119,0,n).kind==USM_HIT_NONE);checks++;
 printf("%d geometry tests, five phone sizes: 44pt+ rows, arrows, tabs, Close; all scroll rows accessible.\n",checks);
}

